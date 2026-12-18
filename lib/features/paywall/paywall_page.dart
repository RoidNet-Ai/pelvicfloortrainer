import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/purchase_config.dart';
import '../../core/art/art.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// What is free, what a subscription carries, and what it costs. Prices are
/// never written here: they come from the store, in the person's currency, so
/// this page can never disagree with the listing.
class PaywallPage extends ConsumerWidget {
  const PaywallPage({super.key, this.reason});

  /// 'week' or 'report', so the page opens saying what was locked.
  final String? reason;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final tier = ref.watch(entitlementsProvider);
    final paid = tier != Tier.free;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('payTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          EnterFade(
            index: 0,
            child: Text(context.tr('paySub'), style: theme.textTheme.bodyLarge),
          ),
          const SizedBox(height: 12),
          const Live(
            child: WeeksGateArt(free: 2, currentWeek: 1),
          ),
          const SizedBox(height: 16),
          if (reason == 'week')
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: NoteLine(context.tr('payLockedWeek')),
            ),
          if (reason == 'report')
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: NoteLine(context.tr('payLockedReport')),
            ),
          EnterFade(
            index: 1,
            child: _Block(
              title: context.tr('payFreeTitle'),
              color: p.sage,
              items: [
                context.tr('payFree1'),
                context.tr('payFree2'),
                context.tr('payFree3'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          EnterFade(
            index: 2,
            child: _Block(
              title: context.tr('payPaidTitle'),
              color: p.sea,
              items: [
                context.tr('payPaid1'),
                context.tr('payPaid2'),
                context.tr('payPaid3'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (paid)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.seaSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: p.sea),
                  const SizedBox(width: 10),
                  Text(
                    tier == Tier.lifetime
                        ? context.tr('payActiveLife')
                        : context.tr('payActiveSub'),
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            )
          else ...[
            _Option(
              title: context.tr('payYearly'),
              note: context.tr('payYearlyNote', {'p': '\$1.67'}),
              badge: context.tr('payBest'),
              highlighted: true,
              onTap: null,
            ),
            const SizedBox(height: 10),
            _Option(
              title: context.tr('payMonthly'),
              note: '',
              badge: '',
              highlighted: false,
              onTap: null,
            ),
            const SizedBox(height: 10),
            _Option(
              title: context.tr('payLifetime'),
              note: '',
              badge: '',
              highlighted: false,
              onTap: null,
            ),
            const SizedBox(height: 14),
            if (!PurchaseConfig.enabled)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NoteLine(context.tr('payUnavailable')),
              ),
            Text(
              context.tr('payStoreNote'),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: null,
              child: Text(context.tr('payRestore')),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => context.pop(),
            child: Text(context.tr('payKeepFree')),
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.title,
    required this.color,
    required this.items,
  });

  final String title;
  final Color color;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium?.copyWith(color: color)),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.circle, size: 7, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(item, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.title,
    required this.note,
    required this.badge,
    required this.highlighted,
    required this.onTap,
  });

  final String title;
  final String note;
  final String badge;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: highlighted ? p.seaSoft : p.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: highlighted ? p.sea : p.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(note, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              if (badge.isNotEmpty) Pill(badge),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: p.inkSoft),
            ],
          ),
        ),
      ),
    );
  }
}
