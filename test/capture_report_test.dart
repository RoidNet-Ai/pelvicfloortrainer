// Home captures only: a small import graph so the test compiler stays inside
// this machine's memory. Writes fastlane/screenshots/<locale>/raw/05.png.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pelvicfloortrainer/core/l10n/strings.dart';
import 'package:pelvicfloortrainer/core/report/report_pdf.dart';
import 'package:pelvicfloortrainer/core/state/app_state.dart';
import 'package:pelvicfloortrainer/core/theme/app_theme.dart';
import 'package:pelvicfloortrainer/features/report/report_page.dart';
import 'support/capture_device.dart';
import 'support/pro_billing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _seed({required String code}) {
  final start = DateTime(2026, 10, 2);
  final today = DateTime(2026, 12, 18);
  final sessions = <Map<String, dynamic>>[];
  final logs = <Map<String, dynamic>>[];
  for (var d = 0; d <= today.difference(start).inDays; d++) {
    final day = start.add(Duration(days: d));
    final key =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    if (d % 7 != 6) {
      final isToday = d == today.difference(start).inDays;
      final done = isToday ? 1 : (d % 10 == 0 ? 1 : (d % 4 == 0 ? 2 : 3));
      for (var slot = 0; slot < done; slot++) {
        sessions.add({
          'day': key,
          'slot': slot,
          'hold': d < 21 ? 5 : (d < 42 ? 7 : (d < 63 ? 8 : 10)),
          'contractions': d < 21 ? 8 : (d < 49 ? 10 : 12),
        });
      }
    }
    if (d % 2 == 0 && d > 20) {
      final t = d / 77.0;
      final base = 3.0 * (1 - t);
      final wobble = d % 6 == 0 ? 0.6 : -0.2;
      final leaks = (base + wobble).round().clamp(0, 4);
      logs.add({
        'day': key,
        'leaks': leaks,
        'pads': (base * 0.8).round().clamp(0, 3),
        'urgency': (base * 0.7).round().clamp(0, 3),
        'pain': 0,
        'note': '',
      });
    }
  }
  return jsonEncode({
    'themeCode': 'system',
    'localeCode': code,
    'onboarded': true,
    'disclaimerAccepted': true,
    'path': 'women',
    'start': start.toIso8601String(),
    'times': ['07:30', '13:00', '20:00'],
    'remindersOn': true,
    'audioCues': true,
    'vibrationCues': true,
    'sessions': sessions,
    'logs': logs,
  });
}

Future<void> _loadFonts() async {
  const families = {
    'Noto Sans': [
      'assets/fonts/noto/NotoSans-Regular.ttf',
      'assets/fonts/noto/NotoSans-Bold.ttf',
    ],
    'Almarai': [
      'assets/fonts/almarai/Almarai-Regular.ttf',
      'assets/fonts/almarai/Almarai-Bold.ttf',
      'assets/fonts/almarai/Almarai-ExtraBold.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
  var dir = Directory(Platform.resolvedExecutable).parent;
  while (dir.path != dir.parent.path) {
    final file = File(
        '${dir.path}/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (file.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      await loader.load();
      return;
    }
    dir = dir.parent;
  }
}

void main() {
  // A plain `flutter test` must not write committed store art. This file writes
  // into fastlane/screenshots/<locale>/raw/, a shipped path, so every suite run
  // rewrote it. The capture pass runs when a person asks for it:
  //
  //   CAPTURE_RAW=1 flutter test test/capture_home_test.dart
  //
  // Without it the file is skipped and says so, rather than passing quietly.
  if (Platform.environment['CAPTURE_RAW'] != '1') {
    test('capture the store raw frames', () {},
        skip: 'set CAPTURE_RAW=1 to render the raw frames into '
            'fastlane/screenshots: a plain test run does not write store art');
    return;
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });

  for (final (locale, code) in [('en-US', 'en'), ('ar-SA', 'ar'), ('tr-TR', 'tr')]) {
    testWidgets('capture report $locale', (tester) async {
      SharedPreferences.setMockInitialValues({'pft_state_v1': _seed(code: code)});
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey();
      tester.view.physicalSize = capturePhysicalSize;
      tester.view.devicePixelRatio = capturePixelRatio;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            prefsProvider.overrideWithValue(prefs),
            ...proBillingOverrides,
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(Brightness.light, arabic: code == 'ar'),
              locale: Locale(code),
              supportedLocales: const [Locale('en'), Locale('ar'), Locale('tr')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const ReportPage(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 600));
      // The harness fails here, not on his phone, if anything overflowed.
      expect(tester.takeException(), isNull);
      final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      final file = File(captureRawPath(locale, '05'));
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: capturePixelRatio);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        file.parent.createSync(recursive: true);
        file.writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(file.lengthSync(), greaterThan(20000));

      // A store screenshot of a paid screen shows the screen, never the
      // paywall that sells it - and its figures have to agree with each
      // other. This is what goes red when the fixture stops forcing Pro.
      final ctx = tester.element(find.byType(ReportPage));
      expect(find.text(ctx.tr('exportPdf')), findsOneWidget,
          reason: 'the report screenshot rendered the locked view');
      expect(find.text(ctx.tr('paySeeOptions')), findsNothing);
      final numbers = numbersFor(
          AppState.fromJson(jsonDecode(_seed(code: code)) as Map<String, dynamic>),
          DateTime.now());
      expect(numbers.logDays, greaterThan(0),
          reason: 'a report with sessions and no logged days is not a life');
      expect((numbers.adherence * 100).round(),
          (numbers.sessionsDone / numbers.sessionsPlanned * 100).round(),
          reason: 'adherence must be the ratio of the two figures beside it');
      expect(find.text(ctx.d('${numbers.logDays}')), findsOneWidget,
          reason: 'the days-logged figure must be the one on screen');
    });
  }
}
