import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Today: the dose in the open, the three sessions, adherence, and the two
/// things a person needs beside the reps: the symptom log and the report.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    final now = DateTime.now();
    final plan = state.planOn(now);
    final week = state.weekOn(now);
    final rest = state.restToday(now);
    final done = state.sessionsOn(now).length;
    final adherence = state.adherenceOn(now);
    final log = state.logFor(dayKey(now));

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('appName')),
        actions: [
          IconButton(
            tooltip: context.tr('sourcesLink'),
            icon: const Icon(Icons.menu_book_rounded),
            onPressed: () => context.push('/sources'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          PageHeader(
            kicker: context.tr('homeKicker'),
            title: context.tr('homeTitle'),
          ),
          const SizedBox(height: 14),
          const _DoseCard(),
          const SizedBox(height: 14),
          if (rest) _RestCard(week: week) else const SizedBox.shrink(),
          if (rest) const SizedBox(height: 14),
          SectionCard(
            title: context.tr('sessionsToday'),
            trailing: Pill(context.tr('weekOf', {'w': '$week'})),
            child: Column(
              children: [
                for (var i = 0; i < sessionsPerDay; i++)
                  _SessionRow(
                    slot: i,
                    time: state.sessionTimes.length > i
                        ? state.sessionTimes[i]
                        : '',
                    done: state.doneSlot(now, i),
                    plan: plan,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    value: '${(adherence * 100).round()}%',
                    label: context.tr('adherenceLabel'),
                    accent: p.sage,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: context.d('$done'),
                    label: context.tr('sessionsToday'),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    value: state.bestHold == 0
                        ? '-'
                        : context.d('${state.bestHold} s'),
                    label: context.tr('holdsBest'),
                    accent: p.sand,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              context.tr('adherenceSub', {
                'a': '$done',
                'b': '${state.plannedOn(now)}',
              }),
              style: theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: context.tr('quickLog'),
            trailing: TextButton(
              onPressed: () => context.go('/log'),
              child: Text(context.tr('edit')),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('quickLogSub'),
                    style: theme.textTheme.bodyMedium),
                if (log != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Pill('${context.tr('leaks')}: ${context.d('${log.leaks}')}'),
                      Pill('${context.tr('pads')}: ${context.d('${log.pads}')}'),
                      Pill('${context.tr('urgency')}: ${context.d('${log.urgency}')}'),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            child: Column(
              children: [
                NavRow(
                  icon: Icons.insights_rounded,
                  label: context.tr('reportLink'),
                  onTap: () => context.push('/report'),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.calendar_view_week_rounded,
                  label: context.tr('seeProgramme'),
                  onTap: () => context.go('/programme'),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.menu_book_rounded,
                  label: context.tr('sourcesLink'),
                  onTap: () => context.push('/sources'),
                ),
                Divider(color: p.line),
                NavRow(
                  icon: Icons.health_and_safety_outlined,
                  label: context.tr('limitsLink'),
                  onTap: () => context.push('/disclaimer'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          NoteLine(context.tr('offlineNote')),
        ],
      ),
    );
  }
}

/// The first screen carries the clinical dose, because no competitor does.
class _DoseCard extends StatelessWidget {
  const _DoseCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.seaSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.sea.withValues(alpha: 0.25)),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.tr('doseTitle'),
              style: theme.textTheme.titleMedium?.copyWith(color: p.sea)),
          const SizedBox(height: 10),
          Text(context.tr('dose45'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          Text(context.tr('dose44'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.push('/sources'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(context.tr('doseLink')),
            ),
          ),
        ],
      ),
    );
  }
}

class _RestCard extends ConsumerWidget {
  const _RestCard({required this.week});
  final int week;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.sandSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.spa_outlined, size: 20, color: p.sand),
              const SizedBox(width: 8),
              Text(context.tr('restDay'),
                  style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 6),
          Text(context.tr('restDaySub'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton(
              onPressed: () => context.push('/session', extra: 0),
              child: Text(context.tr('trainAnyway')),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.slot,
    required this.time,
    required this.done,
    required this.plan,
  });

  final int slot;
  final String time;
  final bool done;
  final WeekPlan plan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final label = [
      context.tr('sessionOne'),
      context.tr('sessionTwo'),
      context.tr('sessionThree'),
    ][slot];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: done ? p.sage.withValues(alpha: 0.18) : p.cardDeep,
              shape: BoxShape.circle,
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.circle_outlined,
              size: 18,
              color: done ? p.sage : p.inkSoft,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleMedium),
                Text(
                  '${context.d(time)} · ${context.d('${plan.contractions}')} × ${context.d('${plan.holdSeconds} s')}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (!done)
            FilledButton(
              onPressed: () => context.push('/session', extra: slot),
              style: FilledButton.styleFrom(
                minimumSize: const Size(84, 40),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              child: Text(context.tr('startSession')),
            )
          else
            Pill(context.tr('sessionDone'), color: p.sage),
        ],
      ),
    );
  }
}
