import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../state/entitlements.dart';
import '../theme/app_theme.dart';
import 'ad_config.dart';
import 'ads_init.dart';
import 'rewarded_ad.dart';

/// Rewarded entry, visible before the free weeks run out (owner rule):
/// watching one video opens the next locked week for 7 days. Hidden
/// for Pro, when ads are unconfigured, or when every week is open.
class RewardedUnlockCard extends ConsumerWidget {
  const RewardedUnlockCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!AdConfig.isConfigured || AdsInit.pro) {
      return const SizedBox.shrink();
    }
    final tier = ref.watch(entitlementsProvider);
    final rewarded = ref.watch(rewardedWeekProvider);
    final week = nextRewardedWeek(tier, rewarded, DateTime.now());
    if (week == null) return const SizedBox.shrink();
    final p = AppPalette.of(context);
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('rewardedTitle'),
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(context.tr('rewardedSub', {'n': '$week'}),
              style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.play_circle_outline_rounded),
            label: Text(context.tr('rewardedButton', {'n': '$week'})),
            onPressed: () async {
              final runner = ref.read(rewardedAdRunnerProvider);
              final earned = await runner();
              if (!context.mounted) return;
              if (earned) {
                await ref.read(rewardedWeekProvider.notifier).grant(week);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content:
                        Text(context.tr('rewardedDone', {'n': '$week'}))));
              } else {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(context.tr('rewardedFailed'))));
              }
            },
          ),
        ],
      ),
    );
  }
}
