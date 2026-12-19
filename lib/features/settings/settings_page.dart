import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/data/programme.dart';
import '../../core/art/art.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/notifications/reminders.dart';
import '../../core/state/app_state.dart';
import '../../core/state/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('settingsTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          const Live(child: DialArt(height: 74)),
          const SizedBox(height: 6),
          SectionCard(
            title: context.tr('language'),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (code, label) in const [
                  ('en', 'English'),
                  ('ar', 'العربية'),
                  ('tr', 'Türkçe'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: state.localeCode == code,
                    onSelected: (_) => notifier.setLocale(code),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: context.tr('myPath'),
            child: Column(
              children: [
                for (final path in TrainingPath.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ChoiceCard(
                      title: context.tr(_pathKey(path)),
                      subtitle: context.tr(_pathSubKey(path)),
                      selected: state.path == path,
                      onTap: () => notifier.setPath(path),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: context.tr('reminderTimes'),
            child: Column(
              children: [
                for (var i = 0; i < state.sessionTimes.length; i++)
                  NavRow(
                    icon: Icons.alarm_rounded,
                    label: [
                      context.tr('sessionOne'),
                      context.tr('sessionTwo'),
                      context.tr('sessionThree'),
                    ][i],
                    value: context.d(state.sessionTimes[i]),
                    onTap: () => _pickTime(context, ref, i),
                  ),
                _ToggleRow(
                  label: context.tr('reminders'),
                  value: state.remindersOn,
                  onChanged: (on) async {
                    final title = context.tr('appName');
                    final body = context.tr('reminderBody');
                    await notifier.setReminders(on);
                    if (on) {
                      final granted = await Reminders.requestPermission();
                      if (granted) {
                        await Reminders.scheduleDaily(
                          times: state.sessionTimes,
                          title: title,
                          body: body,
                        );
                      }
                    } else {
                      await Reminders.cancelAll();
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            child: Column(
              children: [
                _ToggleRow(
                  label: context.tr('audioCues'),
                  value: state.audioCues,
                  onChanged: notifier.setAudio,
                ),
                _ToggleRow(
                  label: context.tr('vibrationCues'),
                  value: state.vibrationCues,
                  onChanged: notifier.setVibration,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            title: context.tr('aboutTitle'),
            child: Column(
              children: [
                NavRow(
                  icon: Icons.privacy_tip_outlined,
                  label: context.tr('privacy'),
                  onTap: () => launchUrl(Uri.parse(AppConfig.privacyPolicyUrl),
                      mode: LaunchMode.externalApplication),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.description_outlined,
                  label: context.tr('terms'),
                  onTap: () => launchUrl(Uri.parse(AppConfig.termsOfUseUrl),
                      mode: LaunchMode.externalApplication),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.workspace_premium_outlined,
                  label: context.tr('payManage'),
                  value: switch (ref.watch(entitlementsProvider)) {
                    Tier.free => context.tr('payFree'),
                    Tier.subscriber => context.tr('payActiveSub'),
                    Tier.lifetime => context.tr('payActiveLife'),
                  },
                  onTap: () => context.push('/paywall'),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.menu_book_rounded,
                  label: context.tr('sourcesLink'),
                  onTap: () => context.push('/sources'),
                ),
                Divider(color: p.line),
                // Contact by market: Arabic UI = WhatsApp first;
                // English/Turkish = support email first, WhatsApp
                // secondary. Number never shown as text.
                if (Localizations.localeOf(context).languageCode ==
                    'ar')
                  NavRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: context.tr('contactUs'),
                    onTap: () => launchUrl(
                      Uri.parse(AppConfig.getWhatsappUrl('ar')),
                      mode: LaunchMode.externalApplication,
                    ),
                  )
                else ...[
                  NavRow(
                    icon: Icons.mail_outline_rounded,
                    label: context.tr('emailSupport'),
                    onTap: () => launchUrl(
                      Uri.parse(AppConfig.supportEmailUrl),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  Divider(color: p.line),
                  NavRow(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: context.tr('contactWhatsApp'),
                    onTap: () => launchUrl(
                      Uri.parse(AppConfig.getWhatsappUrl(
                          Localizations.localeOf(context)
                              .languageCode)),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ],
                Divider(color: p.line),
                NavRow(
                  icon: Icons.star_outline_rounded,
                  label: context.tr('rateApp'),
                  onTap: () => _rate(context),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.apps_rounded,
                  label: context.tr('ourApps'),
                  onTap: () => launchUrl(Uri.parse(AppConfig.ourAppsUrl),
                      mode: LaunchMode.externalApplication),
                ),
                Divider(color: p.line),
                FutureBuilder<String>(
                  future: _version(),
                  builder: (context, snap) => NavRow(
                    icon: Icons.info_outline_rounded,
                    label: context.tr('versionLabel'),
                    value: snap.data == null ? '' : context.d(snap.data!),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => _reset(context, ref),
            child: Text(context.tr('resetData')),
          ),
          const SizedBox(height: 10),
          NoteLine(context.tr('offlineNote')),
        ],
      ),
    );
  }

  /// A version string, or nothing at all: a plugin that cannot answer must
  /// not take the settings screen down with it.
  /// Rate button responds on every tap: official rating UI once with
  /// a short timeout, else the store page (owner rule 2026-12-18).
  Future<void> _rate(BuildContext context) async {
    try {
      final review = InAppReview.instance;
      final available = await review
          .isAvailable()
          .timeout(const Duration(seconds: 3));
      if (available) {
        await review.requestReview().timeout(const Duration(seconds: 3));
        return;
      }
    } catch (_) {
      // Fall through to the store page.
    }
    // Fallback store page by platform. The Apple app record does not
    // exist yet (App Store Connect has no create-app API), so iOS opens
    // the App Store search for the exact store name until the numeric
    // app id exists; then this becomes the direct product page.
    final url = Platform.isIOS
        ? 'https://apps.apple.com/search?term='
            '${Uri.encodeComponent(AppConfig.appNameEn)}'
        : AppConfig.playStoreUrl;
    await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
  }

  Future<String> _version() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return '${info.version}+${info.buildNumber}';
    } catch (_) {
      return '';
    }
  }

  String _pathSubKey(TrainingPath path) => switch (path) {
        TrainingPath.men => 'pathMenSub',
        TrainingPath.women => 'pathWomenSub',
        TrainingPath.prenatal => 'pathPrenatalSub',
        TrainingPath.postpartum => 'pathPostpartumSub',
      };

  String _pathKey(TrainingPath path) => switch (path) {
        TrainingPath.men => 'pathMen',
        TrainingPath.women => 'pathWomen',
        TrainingPath.prenatal => 'pathPrenatal',
        TrainingPath.postpartum => 'pathPostpartum',
      };

  Future<void> _pickTime(BuildContext context, WidgetRef ref, int index) async {
    final state = ref.read(appProvider);
    final title = context.tr('appName');
    final body = context.tr('reminderBody');
    final parts = state.sessionTimes[index].split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 8,
        minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final times = [...state.sessionTimes]..[index] = value;
    await ref.read(appProvider.notifier).setTimes(times);
    if (state.remindersOn) {
      await Reminders.scheduleDaily(times: times, title: title, body: body);
    }
  }

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('resetData')),
        content: Text(context.tr('resetConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.tr('delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await Reminders.cancelAll();
    await ref.read(appProvider.notifier).resetAll();
  }
}

/// A label and a switch, without ListTile: the card is a decorated surface, so
/// a ListTile inside it cannot paint its own ink.
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: theme.textTheme.bodyLarge),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
