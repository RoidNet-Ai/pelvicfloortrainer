import 'package:cupertino_ui/cupertino_ui.dart' as cu;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as l10n;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/ads/ads_init.dart';
import 'core/ads/banner_ad_bar.dart';
import 'core/ads/fullscreen_ads.dart';
import 'core/billing/billing.dart';
import 'core/l10n/strings.dart';
import 'core/motion/motion.dart';
import 'core/state/app_state.dart';
import 'core/theme/app_theme.dart';
import 'features/about/disclaimer_page.dart';
import 'features/home/home_page.dart';
import 'features/log/log_page.dart';
import 'features/onboarding/onboarding_page.dart';
import 'features/paywall/paywall_page.dart';
import 'features/programme/programme_page.dart';
import 'features/report/report_page.dart';
import 'features/session/session_page.dart';
import 'features/settings/settings_page.dart';
import 'features/sources/sources_page.dart';

final _router = GoRouter(
  initialLocation: '/today',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/today',
              pageBuilder: (_, _) => appPage(const HomePage()),
            )
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/programme',
              pageBuilder: (_, _) => appPage(const ProgrammePage()),
            )
          ],
        ),
        StatefulShellBranch(
          routes: [GoRoute(path: '/log', builder: (_, _) => const LogPage())],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              pageBuilder: (_, _) => appPage(const SettingsPage()),
            )
          ],
        ),
      ],
    ),
    GoRoute(path: '/sources', pageBuilder: (_, _) => appPage(const SourcesPage())),
    GoRoute(
        path: '/disclaimer',
        pageBuilder: (_, _) => appPage(const DisclaimerPage())),
    GoRoute(path: '/report', pageBuilder: (_, _) => appPage(const ReportPage())),
    GoRoute(
      path: '/paywall',
      pageBuilder: (_, state) =>
          appPage(PaywallPage(reason: state.uri.queryParameters['reason'])),
    ),
    GoRoute(
      path: '/session',
      pageBuilder: (_, state) =>
          appPage(SessionPage(slot: state.extra as int? ?? 0)),
    ),
  ],
);

class PelvicFloorApp extends ConsumerWidget {
  const PelvicFloorApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final billing = ref.watch(billingProvider); // starts billing
    AdsInit.pro = billing.pro; // Pro removes every ad
    final systemLang =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    final lang = state.localeCode == 'system' ? systemLang : state.localeCode;
    final arabic = lang == 'ar';
    final mode = switch (state.themeCode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    return MaterialApp.router(
      routerConfig: _router,
      onGenerateTitle: (ctx) => ctx.tr('appName'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.light, arabic: arabic),
      darkTheme: AppTheme.build(Brightness.dark, arabic: arabic),
      themeMode: mode,
      locale: state.localeCode == 'system' ? null : Locale(state.localeCode),
      supportedLocales: const [Locale('en'), Locale('ar'), Locale('tr')],
      // The list named material and widgets only, so the framework threw
      // "this application's locale, ar, is not supported by all of its
      // localization delegates" on the Arabic boot and the app still drew -
      // nothing showed it until a test booted the app.
      //
      // The cupertino delegate has to come from cupertino_ui, not from
      // flutter_localizations: this MaterialApp is material_ui's, and it
      // asserts against its own package family's classes.
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        l10n.GlobalWidgetsLocalizations.delegate,
        cu.GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        final surface = Theme.of(context).scaffoldBackgroundColor;
        return MotionGate(
          child: AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: surface,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
            systemNavigationBarColor: surface,
            systemNavigationBarIconBrightness:
                dark ? Brightness.light : Brightness.dark,
          ),
            child: _FirstRunGate(child: child!),
          ),
        );
      },
    );
  }
}

/// Sends a first-time user through the introduction and the health note
/// once. Consent/ATT/ads start only after that, never for Pro, and
/// app-open ads only on a warm resume outside the session, the symptom
/// log and the paywall (health-safe placements, 2026-12-19).
class _FirstRunGate extends ConsumerStatefulWidget {
  const _FirstRunGate({required this.child});
  final Widget child;

  @override
  ConsumerState<_FirstRunGate> createState() => _FirstRunGateState();
}

class _FirstRunGateState extends ConsumerState<_FirstRunGate>
    with WidgetsBindingObserver {
  DateTime? _backgroundAt;
  bool _adsStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _backgroundAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final since = _backgroundAt;
      _backgroundAt = null;
      final progress = ref.read(appProvider);
      final pastFirstRun =
          progress.onboarded && progress.disclaimerAccepted;
      final loc = _router.routeInformationProvider.value.uri.path;
      final blocked = const {
        '/session',
        '/log',
        '/paywall',
        '/disclaimer',
        '/report',
      }.contains(loc);
      if (since != null && pastFirstRun && !blocked) {
        FullscreenAds.maybeShowAppOpen(DateTime.now().difference(since));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final pro = ref.watch(billingProvider).pro;
    if (!_adsStarted &&
        state.onboarded &&
        state.disclaimerAccepted &&
        !pro) {
      _adsStarted = true;
      AdsInit.start().then((_) {
        if (AdsInit.adsReady.value) FullscreenAds.preload();
      });
    }
    if (!state.onboarded) return const OnboardingPage();
    if (!state.disclaimerAccepted) return const DisclaimerPage();
    return widget.child;
  }
}

class _Shell extends ConsumerStatefulWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<_Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<_Shell> {
  DateTime? _lastBackPress;

  StatefulNavigationShell get shell => widget.shell;

  @override
  Widget build(BuildContext context) {
    // Double-tap back to exit (RoidNet standards): on the home tab the
    // first back press only shows the prompt, a second press within
    // 2 seconds exits. Back on another tab returns to the home tab
    // first. Inner screens pushed above the shell keep normal back
    // navigation and never reach this handler.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (shell.currentIndex != 0) {
          shell.goBranch(0);
          return;
        }
        final now = DateTime.now();
        if (_lastBackPress == null ||
            now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.tr('pressBackAgainToExit')),
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: shell,
        // Banner above the compact bottom bar, outside the session and
        // never on the symptom-log tab; collapses when unfilled or Pro.
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!ref.watch(billingProvider).pro && shell.currentIndex != 2)
              const BannerAdBar(),
            NavigationBar(
              height: 60,
              selectedIndex: shell.currentIndex,
              onDestinationSelected: (i) =>
                  shell.goBranch(i, initialLocation: i == shell.currentIndex),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.today_outlined),
                  selectedIcon: const Icon(Icons.today_rounded),
                  label: context.tr('today'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.calendar_view_week_outlined),
                  selectedIcon: const Icon(Icons.calendar_view_week_rounded),
                  label: context.tr('week'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.event_note_outlined),
                  selectedIcon: const Icon(Icons.event_note_rounded),
                  label: context.tr('logTitle'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.settings_outlined),
                  selectedIcon: const Icon(Icons.settings_rounded),
                  label: context.tr('settingsTitle'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
