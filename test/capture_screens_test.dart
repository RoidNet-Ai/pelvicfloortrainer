// Capture test: renders the app's own screens with the real widget tree and
// writes them to fastlane/screenshots/<locale>/raw/. The store frames in
// store/make_art.py paste these PNGs, so the art can never drift from the UI.
//
//   flutter test test/capture_screens_test.dart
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
import 'package:pelvicfloortrainer/features/programme/programme_page.dart';
import 'package:pelvicfloortrainer/features/report/report_page.dart';
import 'package:pelvicfloortrainer/features/session/session_page.dart';
import 'package:pelvicfloortrainer/features/settings/settings_page.dart';
import 'package:pelvicfloortrainer/features/sources/sources_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double _width = 1080;
const double _height = 2290;

/// A used programme, so no screen shows an empty state: eleven weeks in, two
/// sessions done today, a symptom log that improves, and a real best hold.
String _seed({required bool arabic}) {
  final start = DateTime(2026, 10, 2);
  final today = DateTime(2026, 12, 18);
  final sessions = <Map<String, dynamic>>[];
  final logs = <Map<String, dynamic>>[];
  for (var d = 0; d <= today.difference(start).inDays; d++) {
    final day = start.add(Duration(days: d));
    final key =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    final rest = d % 7 == 6;
    if (!rest) {
      final done = d % 10 == 0 ? 1 : (d % 4 == 0 ? 2 : 3);
      for (var slot = 0; slot < done; slot++) {
        if (day.isAfter(today.subtract(const Duration(days: 0))) && slot > 1) {
          continue;
        }
        sessions.add({
          'day': key,
          'slot': slot,
          'hold': d < 21 ? 5 : (d < 42 ? 7 : (d < 63 ? 8 : 10)),
          'contractions': d < 21 ? 8 : (d < 49 ? 10 : 12),
        });
      }
    }
    if (d % 2 == 0 && d > 20) {
      final improving = d > 45;
      logs.add({
        'day': key,
        'leaks': improving ? (d % 3 == 0 ? 1 : 0) : (d % 2 == 0 ? 2 : 3),
        'pads': improving ? 1 : 2,
        'urgency': improving ? 1 : 2,
        'pain': 0,
        'note': '',
      });
    }
  }
  return jsonEncode({
    'themeCode': 'system',
    'localeCode': arabic ? 'ar' : 'en',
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

Future<void> _loadIconFont() async {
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
    'Amiri': [
      'assets/fonts/amiri/Amiri-Regular.ttf',
      'assets/fonts/amiri/Amiri-Bold.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  }
}

Future<void> _capture(
  WidgetTester tester, {
  required String path,
  required bool arabic,
  required String locale,
  required Widget page,
  Future<void> Function(WidgetTester tester)? seed,
  double pixelRatio = 3.0,
}) async {
  final key = GlobalKey();
  final prefs = await SharedPreferences.getInstance();
  tester.view.physicalSize = const Size(_width, _height);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.light, arabic: arabic),
          locale: Locale(locale),
          supportedLocales: const [Locale('en'), Locale('ar'), Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: page,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump(const Duration(milliseconds: 600));
  if (seed != null) {
    await seed(tester);
    await tester.pump(const Duration(milliseconds: 300));
  }

  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final file = File(path);
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(bytes, isNotNull);
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
  expect(file.lengthSync(), greaterThan(20000), reason: path);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadIconFont();
    await _loadFonts();
  });

  for (final (locale, arabic) in [('en-US', false), ('ar-SA', true), ('tr-TR', false)]) {
    final screens = <(String, Widget Function())>[
      ('01', () => const HomePage()),
      ('02', () => const SessionPage(slot: 0)),
      ('03', () => const ProgrammePage()),
      ('04', () => const LogPage()),
      ('05', () => const ReportPage()),
      ('06', () => const SourcesPage()),
      ('07', () => const OnboardingPage()),
      ('08', () => const SettingsPage()),
      ('09', () => const DisclaimerPage()),
    ];

    for (final (index, build) in screens) {
      testWidgets('capture $locale $index', (tester) async {
        SharedPreferences.setMockInitialValues({
          'pft_state_v1': _seed(arabic: arabic),
        });
        await _capture(
          tester,
          path: 'fastlane/screenshots/$locale/raw/$index.png',
          arabic: arabic,
          locale: arabic ? 'ar' : (locale == 'tr-TR' ? 'tr' : 'en'),
          page: build(),
          seed: index == '02'
              ? (t) async {
                  // a session mid-hold: let the clock run into the first squeeze
                  for (var i = 0; i < 7; i++) {
                    await t.pump(const Duration(seconds: 1));
                  }
                }
              : null,
        );
      });
    }
  }
}
