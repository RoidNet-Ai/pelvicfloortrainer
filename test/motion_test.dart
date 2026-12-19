// Proof for the motion pass. Every claim about movement in this app is
// asserted here, so deleting an animation breaks a test instead of quietly
// shipping a still screen. Nothing here looks at a screenshot: it measures
// the thing that moves.
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pelvicfloortrainer/core/art/art.dart';
import 'package:pelvicfloortrainer/core/motion/motion.dart';
import 'package:pelvicfloortrainer/core/state/app_state.dart';
import 'package:pelvicfloortrainer/core/theme/app_theme.dart';
import 'package:pelvicfloortrainer/features/home/home_page.dart';
import 'package:pelvicfloortrainer/features/log/log_page.dart';
import 'package:pelvicfloortrainer/features/programme/programme_page.dart';
import 'package:pelvicfloortrainer/features/report/report_page.dart';
import 'package:pelvicfloortrainer/features/settings/settings_page.dart';
import 'support/pro_billing.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _seed() {
  final start = DateTime(2026, 10, 2);
  final sessions = <Map<String, dynamic>>[];
  for (var d = 0; d < 21; d++) {
    if (d % 7 == 6) continue;
    final day = start.add(Duration(days: d));
    final key =
        '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    for (var slot = 0; slot < 3; slot++) {
      sessions.add({
        'day': key,
        'slot': slot,
        'hold': 5,
        'contractions': 8,
      });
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
    'logs': [],
  });
}

/// A phone-shaped screen, with or without the system's reduced-motion setting.
Widget _app(Widget child, {bool reduced = false}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.light, arabic: false),
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(400, 900),
        disableAnimations: reduced,
      ),
      child: child,
    ),
  );
}

Widget _seeded(Widget child, SharedPreferences prefs, {bool reduced = false}) {
  return ProviderScope(
    overrides: [
            prefsProvider.overrideWithValue(prefs),
            ...proBillingOverrides,
          ],
    child: _app(child, reduced: reduced),
  );
}

/// The scale our press feedback is currently applying.
double _pressScale(WidgetTester tester) {
  final transform = tester.widget<Transform>(
    find
        .descendant(
          of: find.byType(PressFeedback),
          matching: find.byType(Transform),
        )
        .first,
  );
  // The x axis of the scale matrix: getMaxScaleOnAxis would report the
  // untouched z axis and always say 1.
  return transform.transform.storage[0];
}

double _opacityAbove(WidgetTester tester, Key key) {
  return tester
      .widget<Opacity>(
        find.ancestor(of: find.byKey(key), matching: find.byType(Opacity)).first,
      )
      .opacity;
}

/// The bytes of one repaint boundary right now, for comparing two moments.
Future<List<int>> _frame(WidgetTester tester, GlobalKey key) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  late List<int> bytes;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    bytes = data!.buffer.asUint8List();
    image.dispose();
  });
  return bytes;
}

Future<void> _pumpSeconds(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/package_info'),
      (call) async => <String, dynamic>{
        'appName': 'Pelvic Floor Trainer',
        'packageName': 'com.roidnet.pelvicfloortrainer',
        'version': '1.0.0',
        'buildNumber': '1',
      },
    );
  });

  testWidgets('the primary control gives under the thumb and returns to rest',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(Scaffold(
      body: Center(
        child: PressFeedback(
          child: FilledButton(
            onPressed: () => taps++,
            child: const Text('Start session'),
          ),
        ),
      ),
    )));
    expect(_pressScale(tester), closeTo(1, 0.001));

    final finger =
        await tester.startGesture(tester.getCenter(find.byType(FilledButton)));
    await tester.pump();
    await tester.pump(Motion.quick);
    expect(_pressScale(tester), lessThan(0.99),
        reason: 'the control has to answer the thumb');

    await finger.up();
    await tester.pump();
    await tester.pump(Motion.quick);
    expect(_pressScale(tester), closeTo(1, 0.001),
        reason: 'and come back to rest, not stay shrunk');
    expect(taps, 1, reason: 'the press must still be a tap');
  });

  testWidgets('reduce motion: the control does not move under the thumb',
      (tester) async {
    await tester.pumpWidget(_app(
      Scaffold(
        body: Center(
          child: PressFeedback(
            child: FilledButton(onPressed: () {}, child: const Text('Start')),
          ),
        ),
      ),
      reduced: true,
    ));
    final finger =
        await tester.startGesture(tester.getCenter(find.byType(FilledButton)));
    await tester.pump();
    await tester.pump(Motion.quick);
    expect(_pressScale(tester), closeTo(1, 0.001));
    await finger.up();
  });

  testWidgets('a number counts to its new value instead of jumping',
      (tester) async {
    double value = 0;
    late StateSetter setValue;
    await tester.pumpWidget(_app(Scaffold(
      body: Center(
        child: StatefulBuilder(
          builder: (context, setState) {
            setValue = setState;
            return AnimatedCount(
              value: value,
              format: (v) => '${v.round()}',
            );
          },
        ),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);

    setValue(() => value = 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    final mid = int.parse(tester.widget<Text>(find.byType(Text)).data!);
    expect(mid, greaterThan(0));
    expect(mid, lessThan(100), reason: 'a figure that jumps is not counting');

    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('reduce motion: the number is simply the number', (tester) async {
    double value = 0;
    late StateSetter setValue;
    await tester.pumpWidget(_app(
      Scaffold(
        body: Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              setValue = setState;
              return AnimatedCount(value: value, format: (v) => '${v.round()}');
            },
          ),
        ),
      ),
      reduced: true,
    ));
    setValue(() => value = 100);
    await tester.pump();
    expect(find.text('100'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('the twelve-week bars grow into place, then hold still',
      (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(_app(
      RepaintBoundary(key: key, child: const WeeksArt(currentWeek: 5)),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    final early = await _frame(tester, key);
    await tester.pump(const Duration(milliseconds: 900));
    final grown = await _frame(tester, key);
    expect(grown, isNot(equals(early)),
        reason: 'bars that never move are bars with no animation left');

    await _pumpSeconds(tester, 2);
    final later = await _frame(tester, key);
    expect(later, equals(grown), reason: 'the bars end at rest');
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('reduce motion: the bars are already in place', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(_app(
      RepaintBoundary(key: key, child: const WeeksArt(currentWeek: 5)),
      reduced: true,
    ));
    await tester.pump(const Duration(milliseconds: 16));
    final first = await _frame(tester, key);
    await tester.pump(const Duration(milliseconds: 900));
    final later = await _frame(tester, key);
    expect(later, equals(first));
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('rows enter instead of appearing', (tester) async {
    await tester.pumpWidget(_app(Scaffold(
      body: Column(
        children: [
          for (var i = 0; i < 3; i++)
            EnterFade(
              index: i,
              child: SizedBox(
                key: ValueKey('row-$i'),
                height: 40,
                child: Text('row $i'),
              ),
            ),
        ],
      ),
    )));
    await tester.pump(const Duration(milliseconds: 16));
    final earlyOpacity = _opacityAbove(tester, const ValueKey('row-2'));
    final earlyTop = tester.getTopLeft(find.byKey(const ValueKey('row-2'))).dy;
    expect(earlyOpacity, lessThan(0.5),
        reason: 'the last row starts unseen, not already on screen');

    await tester.pump(const Duration(milliseconds: 1000));
    final settledOpacity = _opacityAbove(tester, const ValueKey('row-2'));
    final settledTop = tester.getTopLeft(find.byKey(const ValueKey('row-2'))).dy;
    expect(settledOpacity, 1.0);
    expect(earlyTop - settledTop, greaterThan(2),
        reason: 'the row has to rise the last few pixels');
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('reduce motion: rows are simply there', (tester) async {
    await tester.pumpWidget(_app(
      Scaffold(
        body: Column(
          children: [
            for (var i = 0; i < 3; i++)
              EnterFade(
                index: i,
                child: SizedBox(
                  key: ValueKey('row-$i'),
                  height: 40,
                  child: Text('row $i'),
                ),
              ),
          ],
        ),
      ),
      reduced: true,
    ));
    await tester.pump(const Duration(milliseconds: 16));
    expect(_opacityAbove(tester, const ValueKey('row-2')), 1.0);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a pushed page rises into place, it does not slide in',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/a',
      routes: [
        GoRoute(
          path: '/a',
          pageBuilder: (context, state) => appPage(Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => GoRouter.of(context).push('/b'),
                child: const Text('open'),
              ),
            ),
          )),
        ),
        GoRoute(
          path: '/b',
          pageBuilder: (context, state) => appPage(const Scaffold(
            body: ColoredBox(
              key: ValueKey('page-b'),
              color: Color(0xFFFFFFFF),
              child: Center(child: Text('b')),
            ),
          )),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.light, arabic: false),
      routerConfig: router,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final early = tester.getRect(find.byKey(const ValueKey('page-b')));
    final earlyOpacity = _opacityAbove(tester, const ValueKey('page-b'));

    await tester.pump(const Duration(milliseconds: 500));
    final settled = tester.getRect(find.byKey(const ValueKey('page-b')));
    expect(_opacityAbove(tester, const ValueKey('page-b')), 1.0);
    expect(earlyOpacity, lessThan(1.0), reason: 'the page fades in as it moves');
    expect(settled.width, greaterThan(early.width),
        reason: 'the page grows into its size');
    expect(early.center.dx, closeTo(settled.center.dx, 0.5),
        reason: 'no sideways slide: it stays in the same column');
    expect(early.top, greaterThan(settled.top),
        reason: 'it comes up from below');
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('reduce motion: a pushed page is simply there', (tester) async {
    final router = GoRouter(
      initialLocation: '/a',
      routes: [
        GoRoute(
          path: '/a',
          pageBuilder: (context, state) => appPage(Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => GoRouter.of(context).push('/b'),
                child: const Text('open'),
              ),
            ),
          )),
        ),
        GoRoute(
          path: '/b',
          pageBuilder: (context, state) => appPage(const Scaffold(
            body: ColoredBox(
              key: ValueKey('page-b'),
              color: Color(0xFFFFFFFF),
              child: Center(child: Text('b')),
            ),
          )),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.light, arabic: false),
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 900),
          disableAnimations: true,
        ),
        child: child!,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump();
    final first = tester.getRect(find.byKey(const ValueKey('page-b')));
    expect(find.byType(PageRise), findsNothing,
        reason: 'reduce motion must not wrap the page in a movement at all');
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getRect(find.byKey(const ValueKey('page-b'))), first);
  });

  for (final (name, page) in <(String, Widget)>[
    ('today', const HomePage()),
    ('programme', const ProgrammePage()),
    ('log', const LogPage()),
    ('settings', const SettingsPage()),
    ('report', const ReportPage()),
  ]) {
    testWidgets('$name comes to rest: nothing loops', (tester) async {
      SharedPreferences.setMockInitialValues(
          {'pft_state_v1': _seed()});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(_seeded(page, prefs));
      await _pumpSeconds(tester, 8);
      expect(tester.binding.transientCallbackCount, 0,
          reason: '$name is still drawing frames after it settled');
      expect(tester.takeException(), isNull);
    });

    testWidgets('reduce motion: $name is still from the first frame',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'pft_state_v1': _seed()});
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey();
      await tester.pumpWidget(_seeded(
        RepaintBoundary(key: key, child: page),
        prefs,
        reduced: true,
      ));
      // Two frames: a zero-duration animation still needs one to land, and
      // what matters is that nothing moves after that.
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.binding.transientCallbackCount, 0,
          reason: '$name animates under reduce motion');
      final first = await _frame(tester, key);
      await _pumpSeconds(tester, 2);
      expect(await _frame(tester, key), equals(first),
          reason: '$name moved after the first frame under reduce motion');
    });
  }
}
