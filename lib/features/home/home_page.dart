import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ads/rewarded_unlock_card.dart';
import '../../core/art/art.dart';
import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Today. One picture, one number, one action. Everything else is below the
/// fold on purpose: a person opens this with a phone in one hand.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    final now = DateTime.now();
    final plan = state.planOn(now);
    final week = state.weekOn(now);
    final rest = state.restToday(now);
    final done = state.sessionsOn(now).length;
    final next = rest ? 0 : (done < sessionsPerDay ? done : sessionsPerDay);
    final allDone = !rest && done >= sessionsPerDay;
    final log = state.logFor(dayKey(now));

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('appName')),
        actions: [
          IconButton(
            tooltip: context.tr('sourcesLink'),
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/sources'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          _Hero(
            week: week,
            done: done,
            rest: rest,
            allDone: allDone,
            plan: plan,
            onStart: () => context.push('/session', extra: next),
          ),
          const SizedBox(height: 22),
          EnterFade(
            index: 1,
            child: Row(
            children: [
              Expanded(
                child: StatTile(
                  value: '${(state.adherenceOn(now) * 100).round()}%',
                  count: state.adherenceOn(now) * 100,
                  format: (v) => '${v.round()}%',
                  label: context.tr('adherenceLabel'),
                  accent: p.sage,
                ),
              ),
              Expanded(
                child: StatTile(
                  value: context.d('$done/$sessionsPerDay'),
                  count: done.toDouble(),
                  format: (v) => context.d('${v.round()}/$sessionsPerDay'),
                  label: context.tr('sessionsToday'),
                ),
              ),
              Expanded(
                child: StatTile(
                  value: state.bestHold == 0
                      ? '-'
                      : Strings.of(context).quantity(
                          '${state.bestHold}', context.tr('secShort')),
                  count: state.bestHold.toDouble(),
                  format: (v) => v.round() == 0
                      ? '-'
                      : Strings.of(context).quantity(
                          '${v.round()}', context.tr('secShort')),
                  label: context.tr('holdsBest'),
                  accent: p.sand,
                ),
              ),
            ],
            ),
          ),
          const SizedBox(height: 24),
          const RewardedUnlockCard(),
          const EnterFade(index: 2, child: _DoseCard()),
          const SizedBox(height: 20),
          EnterFade(index: 3, child: _Rows(logToday: log != null)),
        ],
      ),
    );
  }
}

/// The first screen: the lift, the day's count, one button.
/// Three dots: the day's three sessions, filled as they are done.
/// The day finishing is worth one small movement, once: the three marks settle
/// together, then stay still.
class _DayPulse extends StatefulWidget {
  const _DayPulse({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_DayPulse> createState() => _DayPulseState();
}

class _DayPulseState extends State<_DayPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward();
  }

  @override
  void didUpdateWidget(covariant _DayPulse old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        // A single soft swell: up to 1.06 and back, no bounce loop.
        final swell = math.sin(Curves.easeOut.transform(_c.value) * math.pi);
        return Transform.scale(scale: 1 + 0.06 * swell, child: child);
      },
      child: widget.child,
    );
  }
}

class _SessionDots extends StatelessWidget {
  const _SessionDots({required this.done, required this.rest});

  final int done;
  final bool rest;

  bool get allDone => done >= sessionsPerDay;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < sessionsPerDay; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          AnimatedContainer(
            // Each mark fills a beat after the one before it.
            duration: Motion.d(context, Duration(milliseconds: 260 + i * 90)),
            curve: Motion.enter,
            width: i == done && !rest && !allDone ? 38 : 30,
            height: 6,
            decoration: BoxDecoration(
              color: rest
                  ? p.line
                  : i < done
                      ? p.sea
                      : (i == done ? p.sand : p.cardDeep),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ],
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.week,
    required this.done,
    required this.rest,
    required this.allDone,
    required this.plan,
    required this.onStart,
  });

  final int week;
  final int done;
  final bool rest;
  final bool allDone;
  final WeekPlan plan;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);

    final title = rest
        ? context.tr('restDay')
        : allDone
            ? context.tr('sessionDone')
            : context.tr('sessionCount', {
                'a': '${done + 1}',
                'b': '$sessionsPerDay',
              });
    final sub = rest
        ? context.tr('restDaySub')
        : context.tr('sessionShape', {
            'c': '${plan.contractions}',
            'h': Strings.of(context).seconds(plan.holdSeconds),
            'r': Strings.of(context).seconds(plan.restSeconds),
          });
    final cta = rest
        ? context.tr('trainAnyway')
        : allDone
            ? context.tr('openLog')
            : context.tr('startSession');

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [p.seaSoft.withValues(alpha: 0.55), p.card],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.line),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Pill(context.tr('weekOf', {'w': '$week'})),
              const Spacer(),
              Text(
                context.tr('today'),
                style: theme.textTheme.labelMedium?.copyWith(color: p.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LiftArt(height: 140, breathe: !rest),
          const SizedBox(height: 2),
          _DayPulse(active: allDone && !rest, child: _SessionDots(done: done, rest: rest)),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.displayLarge?.copyWith(fontSize: 36),
          ),
          const SizedBox(height: 6),
          Text(sub, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          PressFeedback(
            child: FilledButton(
              onPressed: onStart,
              child: AnimatedSwitcher(
                duration: Motion.d(context, Motion.quick),
                child: Text(cta, key: ValueKey(cta)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The dose, kept quiet but always on the first screen: this is the thing no
/// competitor says.
class _DoseCard extends StatelessWidget {
  const _DoseCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.seaSoft.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('doseTitle'),
            style: theme.textTheme.labelMedium?.copyWith(color: p.sea),
          ),
          const SizedBox(height: 8),
          Text(context.tr('dose45'), style: theme.textTheme.bodyLarge),
          const SizedBox(height: 10),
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

class _Rows extends StatelessWidget {
  const _Rows({required this.logToday});
  final bool logToday;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          NavRow(
            icon: Icons.edit_note_rounded,
            label: context.tr('logTitle'),
            value: logToday ? context.tr('logSaved') : null,
            onTap: () => context.go('/log'),
          ),
          Divider(color: p.line),
          NavRow(
            icon: Icons.calendar_view_week_rounded,
            label: context.tr('seeProgramme'),
            onTap: () => context.go('/programme'),
          ),
          Divider(color: p.line),
          NavRow(
            icon: Icons.insights_rounded,
            label: context.tr('reportLink'),
            onTap: () => context.push('/report'),
          ),
          Divider(color: p.line),
          NavRow(
            icon: Icons.health_and_safety_outlined,
            label: context.tr('limitsLink'),
            onTap: () => context.push('/disclaimer'),
          ),
        ],
      ),
    );
  }
}
