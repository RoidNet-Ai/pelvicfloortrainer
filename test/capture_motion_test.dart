// Motion frames, for looking at rather than shipping: the same screens at
// different moments of an animation. Writes /tmp/motion/*.png.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pelvicfloortrainer/core/state/app_state.dart';
import 'package:pelvicfloortrainer/core/theme/app_theme.dart';
import 'package:pelvicfloortrainer/features/about/disclaimer_page.dart';
import 'package:pelvicfloortrainer/features/home/home_page.dart';
import 'package:pelvicfloortrainer/features/log/log_page.dart';
import 'package:pelvicfloortrainer/features/onboarding/onboarding_page.dart';
import 'package:pelvicfloortrainer/features/paywall/paywall_page.dart';
import 'package:pelvicfloortrainer/features/settings/settings_page.dart';
import 'package:pelvicfloortrainer/features/programme/programme_page.dart';
import 'package:pelvicfloortrainer/features/session/session_page.dart';
import 'package:pelvicfloortrainer/core/state/cues.dart';
import 'support/pro_billing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _seed() {
  final start = DateTime(2026, 10, 2);
  final today = DateTime(2026, 12, 18);
  final sessions = <Map<String, dynamic>>[];
  final logs = <Map<String, dynamic>>[];
  for (var d = 0; d <= today.difference(start).inDays; d++) {
    final day = start.add(Duration(days: d));
    final key =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    // The log tells the same story as the sessions: a person who trained 199
    // times kept a symptom diary too, and it improved.
    if (d % 3 != 1 && d > 0) {
      final t = d / 78.0;
      final leaks = (2.0 * (1 - t)).round().clamp(0, 3);
      logs.add({
        'day': key,
        'leaks': leaks,
        'pads': (leaks * 0.6).round().clamp(0, 2),
        'urgency': (leaks * 0.7).round().clamp(0, 2),
        'pain': 0,
        'note': '',
      });
    }
    if (d % 7 != 6) {
      final done = d == today.difference(start).inDays ? 1 : 3;
      for (var slot = 0; slot < done; slot++) {
        sessions.add({
          'day': key,
          'slot': slot,
          'hold': 10,
          'contractions': 12,
        });
      }
    }
  }
  return jsonEncode({
    'themeCode': 'system',
    'localeCode': 'en',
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

Future<void> _shoot(WidgetTester tester, GlobalKey key, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('/tmp/motion/$name.png');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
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
    await _loadFonts();
  });

  testWidgets('home breath frames', (tester) async {
    SharedPreferences.setMockInitialValues({'pft_state_v1': _seed()});
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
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
            theme: AppTheme.build(Brightness.light, arabic: false),
            home: const HomePage(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await _shoot(tester, key, 'home_0_out');
    await tester.pump(const Duration(milliseconds: 1200));
    await _shoot(tester, key, 'home_1_in');
    await tester.pump(const Duration(milliseconds: 600));
    await _shoot(tester, key, 'home_2_settling');
  });

  testWidgets('session phase frames', (tester) async {
    SharedPreferences.setMockInitialValues({'pft_state_v1': _seed()});
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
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
            theme: AppTheme.build(Brightness.light, arabic: false),
            home: SessionPage(slot: 0, cues: Cues.silent()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await _shoot(tester, key, 'session_a');
    await tester.pump(const Duration(milliseconds: 300));
    await _shoot(tester, key, 'session_b');
    await tester.pump(const Duration(seconds: 1));
    await _shoot(tester, key, 'session_c');
    for (var i = 0; i < 500; i++) {
      await tester.pump(const Duration(seconds: 1));
      if (find.text('Session complete').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 60));
    await _shoot(tester, key, 'session_done_early');
    await tester.pump(const Duration(milliseconds: 240));
    await _shoot(tester, key, 'session_done_mid');
    await tester.pump(const Duration(milliseconds: 800));
    await _shoot(tester, key, 'session_done_settled');
  });

  testWidgets('entrance frames', (tester) async {
    SharedPreferences.setMockInitialValues({'pft_state_v1': _seed()});
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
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
            theme: AppTheme.build(Brightness.light, arabic: false),
            home: const ProgrammePage(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await _shoot(tester, key, 'programme_early');
    await tester.pump(const Duration(milliseconds: 260));
    await _shoot(tester, key, 'programme_mid');
    await tester.pump(const Duration(milliseconds: 700));
    await _shoot(tester, key, 'programme_settled');
  });

  testWidgets('imagery frames', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pft_state_v1': _seed(),
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    for (final (name, page) in [
      ('img_paywall', const PaywallPage(reason: 'week')),
      ('img_settings', const SettingsPage()),
      ('img_log', const LogPage()),
      ('img_disclaimer', const DisclaimerPage()),
    ]) {
      final key = GlobalKey();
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
              theme: AppTheme.build(Brightness.light, arabic: false),
              home: page,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      await _shoot(tester, key, name);
    }
  });

  testWidgets('intro page frames', (tester) async {
    SharedPreferences.setMockInitialValues({
      'pft_state_v1': _seed(),
    });
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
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
            theme: AppTheme.build(Brightness.light, arabic: false),
            home: const OnboardingPage(),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/art/onboarding.png'),
        tester.element(find.byType(OnboardingPage)),
      );
    });
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull);
    await _shoot(tester, key, 'intro_1');
    for (final n in [2, 3]) {
      await tester.tap(find.text('Next'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
      await _shoot(tester, key, 'intro_$n');
    }
  });

  testWidgets('reduce motion holds still', (tester) async {
    SharedPreferences.setMockInitialValues({'pft_state_v1': _seed()});
    final prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1080, 2290);
    tester.view.devicePixelRatio = 3.0;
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
            theme: AppTheme.build(Brightness.light, arabic: false),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: HomePage(),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await _shoot(tester, key, 'reduced_0');
    await tester.pump(const Duration(milliseconds: 1600));
    await _shoot(tester, key, 'reduced_1');
    final a = File('/tmp/motion/reduced_0.png').readAsBytesSync();
    final b = File('/tmp/motion/reduced_1.png').readAsBytesSync();
    expect(a.length, b.length);
    expect(a, equals(b), reason: 'reduce motion must not move');
  });
}
