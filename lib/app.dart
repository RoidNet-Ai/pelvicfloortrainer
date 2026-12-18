import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as l10n;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        l10n.GlobalWidgetsLocalizations.delegate,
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

/// Sends a first-time user through the introduction and the health note once.
class _FirstRunGate extends ConsumerWidget {
  const _FirstRunGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    if (!state.onboarded) return const OnboardingPage();
    if (!state.disclaimerAccepted) return const DisclaimerPage();
    return child;
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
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
    );
  }
}
