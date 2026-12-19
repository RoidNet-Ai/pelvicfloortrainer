import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ads/native_ad_card.dart';
import '../../core/ads/rewarded_unlock_card.dart';
import '../../core/art/art.dart';
import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/app_state.dart';
import '../../core/state/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// The whole twelve weeks in one page: what this week asks, and what comes
/// next, so the progression is visible and not a surprise.
class ProgrammePage extends ConsumerWidget {
  const ProgrammePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    final now = DateTime.now();
    final week = state.weekOn(now);
    final current = planFor(state.path, week);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('programmeTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(
            context.tr('weekOf', {'w': '$week'}),
            style: theme.textTheme.labelMedium?.copyWith(
              color: p.sea,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Text(context.tr('programmeSub'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 14),
          EnterFade(index: 1, child: WeeksArt(currentWeek: week)),
          const SizedBox(height: 16),
          EnterFade(
            index: 2,
            child: SectionCard(
            title: context.tr('thisWeek'),
            trailing: Pill(context.tr('currentWeekPill')),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: context.d('${current.contractions}'),
                        count: current.contractions.toDouble(),
                        format: (v) => context.d('${v.round()}'),
                        label: context.tr('contractionsLabel'),
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: Strings.of(context).quantity(
                            '${current.holdSeconds}', context.tr('secShort')),
                        count: current.holdSeconds.toDouble(),
                        format: (v) => Strings.of(context)
                            .quantity('${v.round()}', context.tr('secShort')),
                        label: context.tr('holdLabel'),
                        accent: p.sand,
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: Strings.of(context).quantity(
                            '${current.restSeconds}', context.tr('secShort')),
                        count: current.restSeconds.toDouble(),
                        format: (v) => Strings.of(context)
                            .quantity('${v.round()}', context.tr('secShort')),
                        label: context.tr('restLabel'),
                        accent: p.sage,
                      ),
                    ),
                  ],
                ),
                if (current.quickFlicks > 0) ...[
                  const SizedBox(height: 10),
                  Pill(
                    '${context.tr('quickFlicks')}: ${context.d('${current.quickFlicks}')}',
                    color: p.sand,
                  ),
                ],
                const SizedBox(height: 12),
                NoteLine(
                  '${context.tr('pathLabel')}: ${context.tr(_pathKey(state.path))}'
                  ' · ${context.tr('startedLabel')} ${context.d(_dateLabel(state.startDate))}',
                ),
              ],
            ),
            ),
          ),
          const SizedBox(height: 16),
          Text(context.tr('nextWeeks'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          const RewardedUnlockCard(),
          for (final plan in basePlan) ...[
            EnterFade(
              index: 2 + plan.week,
              child: _WeekRow(
                plan: planFor(state.path, plan.week),
                current: plan.week == week,
                rest: plan.week == week && isRestDay(state.startDate, now),
                locked: !weekUnlocked(
                    ref.watch(entitlementsProvider), plan.week,
                    rewarded: ref.watch(rewardedWeekProvider)),
                onTap: () => context.push('/paywall?reason=week'),
              ),
            ),
            // Native ad in the programme list only (labelled, never in
            // the symptom log or a session), after week 2.
            if (plan.week == 2 &&
                ref.watch(entitlementsProvider) == Tier.free)
              const NativeAdCard(),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => _restart(context, ref),
            child: Text(context.tr('restartProgramme')),
          ),
        ],
      ),
    );
  }

  String _dateLabel(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _pathKey(TrainingPath path) => switch (path) {
        TrainingPath.men => 'pathMen',
        TrainingPath.women => 'pathWomen',
        TrainingPath.prenatal => 'pathPrenatal',
        TrainingPath.postpartum => 'pathPostpartum',
      };

  Future<void> _restart(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('restartProgramme')),
        content: Text(context.tr('restartConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.tr('continueLabel')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(appProvider.notifier).restartProgramme();
    }
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow({
    required this.plan,
    required this.current,
    required this.rest,
    this.locked = false,
    this.onTap,
  });

  final WeekPlan plan;
  final bool current;
  final bool rest;
  final bool locked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return InkWell(
      onTap: locked ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: current ? p.seaSoft : p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: current ? p.sea : p.line),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              context.tr('weekN', {'n': '${plan.week}'}),
              style: theme.textTheme.titleMedium?.copyWith(
                color: current ? p.sea : p.ink,
                fontSize: 14.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${context.d('${plan.contractions}')} × ${context.d('${plan.holdSeconds} s')}'
              ' · ${context.tr('restLabel')} ${context.d('${plan.restSeconds} s')}'
              '${plan.quickFlicks > 0 ? ' · ${context.tr('quickFlicks')} ${context.d('${plan.quickFlicks}')}' : ''}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          if (current) Pill(context.tr('currentWeekPill')),
          if (locked) ...[
            const SizedBox(width: 6),
            Icon(Icons.lock_outline_rounded, size: 16, color: p.inkSoft),
          ],
          if (rest) ...[
            const SizedBox(width: 6),
            Pill(context.tr('restDayPill'), color: p.sand),
          ],
        ],
      ),
      ),
    );
  }
}
