import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/notifications/reminders.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('settingsTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          PageHeader(
            kicker: context.tr('appName'),
            title: context.tr('settingsTitle'),
          ),
          const SizedBox(height: 16),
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
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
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
                  title: Text(context.tr('reminders'),
                      style: theme.textTheme.bodyLarge),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SectionCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: state.audioCues,
                  onChanged: notifier.setAudio,
                  title: Text(context.tr('audioCues'),
                      style: theme.textTheme.bodyLarge),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: state.vibrationCues,
                  onChanged: notifier.setVibration,
                  title: Text(context.tr('vibrationCues'),
                      style: theme.textTheme.bodyLarge),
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
                  icon: Icons.menu_book_rounded,
                  label: context.tr('sourcesLink'),
                  onTap: () => context.push('/sources'),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: context.tr('contactUs'),
                  onTap: () => launchUrl(
                    Uri.parse(AppConfig.getWhatsappUrl(
                        Localizations.localeOf(context).languageCode)),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.apps_rounded,
                  label: context.tr('ourApps'),
                  onTap: () => launchUrl(Uri.parse(AppConfig.ourAppsUrl),
                      mode: LaunchMode.externalApplication),
                ),
                Divider(color: p.line),
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (context, snap) => NavRow(
                    icon: Icons.info_outline_rounded,
                    label: context.tr('versionLabel'),
                    value: snap.hasData
                        ? context.d('${snap.data!.version}+${snap.data!.buildNumber}')
                        : '',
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
