// The backup file is the only way a twelve-week record survives a lost phone,
// so the gate that reads it is tested the way the record is: written, read
// back, and refused when it does not belong.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pelvicfloortrainer/core/data/backup.dart';
import 'package:pelvicfloortrainer/core/data/programme.dart';
import 'package:pelvicfloortrainer/core/l10n/strings.dart';
import 'package:pelvicfloortrainer/core/state/app_state.dart';
import 'package:pelvicfloortrainer/core/theme/app_theme.dart';
import 'package:pelvicfloortrainer/features/settings/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/pro_billing.dart';

AppState _full() => AppState(
      themeCode: 'dark',
      localeCode: 'ar',
      onboarded: true,
      disclaimerAccepted: true,
      path: TrainingPath.prenatal,
      start: DateTime(2026, 10, 2),
      sessionTimes: const ['07:30', '12:00', '20:15'],
      remindersOn: false,
      audioCues: false,
      vibrationCues: true,
      sessions: const [
        SessionRecord(day: '2026-10-02', slot: 0, holdSeconds: 5, contractions: 8),
        SessionRecord(day: '2026-10-03', slot: 1, holdSeconds: 6, contractions: 10),
      ],
      logs: const [
        LogEntry(
            day: '2026-10-02',
            leaks: 1,
            pads: 1,
            urgency: 2,
            pain: 0,
            note: 'after the bus'),
      ],
    );

void main() {
  test('a backup reads back as the diary it was', () {
    final state = _full();
    final read = readBackup(writeBackup(state, now: DateTime(2026, 12, 19)));
    expect(read.ok, isTrue);
    final back = read.state!;
    expect(back.themeCode, 'dark');
    expect(back.localeCode, 'ar');
    expect(back.path, TrainingPath.prenatal);
    expect(back.start, DateTime(2026, 10, 2));
    expect(back.sessionTimes, ['07:30', '12:00', '20:15']);
    expect(back.remindersOn, isFalse);
    expect(back.sessions.length, 2);
    expect(back.sessions.first.holdSeconds, 5);
    expect(back.logs.single.note, 'after the bus');
  });

  test('a file from a newer version is refused, not half-read', () {
    final doc = jsonDecode(writeBackup(_full())) as Map<String, dynamic>;
    doc['schema'] = backupSchemaVersion + 1;
    final read = readBackup(jsonEncode(doc));
    expect(read.ok, isFalse);
    expect(read.problem, BackupProblem.newerVersion);
    expect(read.newerVersion, backupSchemaVersion + 1,
        reason: 'the screen has to be able to name the version it refused');
  });

  test('an older file is migrated forward instead of refused', () {
    // A schema 1 document missing the fields a later release added: the
    // defaults have to carry it, not a crash.
    final old = {
      'format': backupFormatId,
      'schema': 1,
      'exportedAt': '2026-11-01T00:00:00Z',
      'state': {
        'onboarded': true,
        'disclaimerAccepted': true,
        'path': 'men',
        'sessions': <dynamic>[],
        'logs': <dynamic>[],
      },
    };
    final read = readBackup(jsonEncode(old));
    expect(read.ok, isTrue);
    expect(read.state!.path, TrainingPath.men);
    expect(read.state!.sessionTimes, isNotEmpty);
  });

  test('anything that is not this app\'s backup is refused', () {
    for (final text in [
      '',
      '   ',
      'not json at all',
      '[]',
      '{}',
      '{"format":"someotherapp.backup","schema":1,"state":{}}',
      '{"format":"$backupFormatId"}',
      '{"format":"$backupFormatId","schema":1}',
      '{"format":"$backupFormatId","schema":1,"state":"nope"}',
      '{"format":"$backupFormatId","schema":0,"state":{}}',
    ]) {
      final read = readBackup(text);
      expect(read.ok, isFalse, reason: 'accepted: $text');
      expect(read.problem, BackupProblem.notBackup, reason: 'wrong reason: $text');
    }
  });

  test('a truncated file is refused rather than partially restored', () {
    final full = writeBackup(_full());
    final cut = full.substring(0, full.length ~/ 2);
    final read = readBackup(cut);
    expect(read.ok, isFalse);
    expect(read.problem, BackupProblem.notBackup);
  });

  test('a paste that is far too big is refused before it is parsed', () {
    final huge = 'x' * (backupMaxBytes + 1);
    final read = readBackup(huge);
    expect(read.ok, isFalse);
    expect(read.problem, BackupProblem.tooLarge);
  });

  testWidgets('the settings screen says why a newer backup was refused',
      (tester) async {
    SharedPreferences.setMockInitialValues({'pft_state_v1': jsonEncode(_full().toJson())});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        ...proBillingOverrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light, arabic: false),
        home: const SettingsPage(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    final ctx = tester.element(find.byType(SettingsPage));
    final restoreLabel = ctx.tr('backupRestore');
    await tester.scrollUntilVisible(find.text(restoreLabel), 200);
    await tester.tap(find.text(restoreLabel));
    await tester.pump(const Duration(milliseconds: 400));

    final doc = jsonDecode(writeBackup(_full())) as Map<String, dynamic>;
    doc['schema'] = backupSchemaVersion + 1;
    await tester.enterText(find.byType(TextField), jsonEncode(doc));
    await tester.tap(find.text(ctx.tr('continueLabel')));
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text(ctx.tr('backupRefusedNewer', {'v': '${backupSchemaVersion + 1}'})),
      findsOneWidget,
      reason: 'a person pasting a newer file must be told what to do',
    );
  });
}
