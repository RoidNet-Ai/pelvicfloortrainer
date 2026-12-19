import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art/art.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// The health note. Shown once before the first session, and reachable from
/// every screen that could hurt someone.
class DisclaimerPage extends ConsumerWidget {
  const DisclaimerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final accepted = ref.watch(appProvider).disclaimerAccepted;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('disclaimerTitle')),
        automaticallyImplyLeading: accepted,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Live(child: GuardArt(height: 96)),
          const SizedBox(height: 16),
          Text(context.tr('disclaimerBody'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.sandSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.priority_high_rounded, size: 20, color: p.sand),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(context.tr('careUrgent'),
                      style: theme.textTheme.bodyMedium?.copyWith(color: p.ink)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          NoteLine(context.tr('offlineNote')),
          const SizedBox(height: 22),
          if (!accepted)
            PressFeedback(
              child: FilledButton(
                onPressed: () async {
                  await ref.read(appProvider.notifier).acceptDisclaimer();
                },
                child: Text(context.tr('disclaimerAccept')),
              ),
            )
          else
            OutlinedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(context.tr('close')),
            ),
        ],
      ),
    );
  }
}
