// The dialogs have to open at phone width. A button theme with an infinite
// minimum width silently breaks them, so this opens the stop dialog for real.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pelvicfloortrainer/core/state/app_state.dart';
import 'package:pelvicfloortrainer/core/state/cues.dart';
import 'package:pelvicfloortrainer/core/theme/app_theme.dart';
import 'package:pelvicfloortrainer/features/session/session_page.dart';
import 'support/pro_billing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _seed() => jsonEncode({
      'themeCode': 'system',
      'localeCode': 'en',
      'onboarded': true,
      'disclaimerAccepted': true,
      'path': 'women',
      'start': DateTime(2026, 12, 15).toIso8601String(),
      'times': ['07:30', '13:00', '20:00'],
      'remindersOn': false,
      'audioCues': false,
      'vibrationCues': false,
      'sessions': [],
      'logs': [],
    });

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'xyz.luan/audioplayers',
      'xyz.luan/audioplayers.global',
    ]) {
      messenger.setMockMethodCallHandler(
          MethodChannel(name), (call) async => null);
    }
    for (final name in [
      'xyz.luan/audioplayers.global/events',
      'xyz.luan/audioplayers/events/0',
    ]) {
      messenger.setMockStreamHandler(
        EventChannel(name),
        MockStreamHandler.inline(onListen: (arguments, events) {}),
      );
    }
  });

  testWidgets('stop dialog opens at phone width', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pft_tier_v1': 'subscriber',
      'pft_state_v1': _seed(),
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
            prefsProvider.overrideWithValue(prefs),
            ...proBillingOverrides,
          ],
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, arabic: false),
          home: SessionPage(slot: 0, cues: Cues.silent()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Stop'), findsWidgets);
  });
}
