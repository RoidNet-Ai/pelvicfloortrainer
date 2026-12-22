import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ads/fullscreen_ads.dart';
import '../../core/review_prompt.dart';
import '../../core/data/phases.dart';
import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/app_state.dart';
import '../../core/state/cues.dart';
import '../../core/state/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// One guided session. The screen, the tone and the buzz all read from the
/// same phase list, so they cannot drift apart. The phone can stay in a
/// pocket: the tone and the buzz carry the cue.
class SessionPage extends ConsumerStatefulWidget {
  const SessionPage({super.key, required this.slot, this.cues});

  final int slot;

  /// Injected only by tests and previews, where there is no audio platform.
  final Cues? cues;

  @override
  ConsumerState<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends ConsumerState<SessionPage>
    with TickerProviderStateMixin {
  late final AppState _state = ref.read(appProvider);

  /// Free forever (2026-12-19): when the current week is locked, the
  /// daily beginner session (week 1 plan) still runs. Pro and rewarded
  /// weeks run their real plan. No ad ever appears inside a session.
  late final bool _beginner = !weekUnlocked(
    ref.read(entitlementsProvider),
    _state.planOn(DateTime.now()).week,
    rewarded: ref.read(rewardedWeekProvider),
  );
  late final WeekPlan _plan = _beginner
      ? planFor(_state.path, 1)
      : _state.planOn(DateTime.now());
  late final List<Phase> _phases = buildPhases(_plan);
  late final Cues _cues = widget.cues ?? Cues();

  Timer? _timer;
  int _index = 0;
  int _remaining = 0;
  bool _paused = false;
  bool _finished = false;

  /// The hold draining, continuously, not once a second. The timer still owns
  /// the logic; this only owns what the eye sees.
  late final AnimationController _drain = AnimationController(
    vsync: this,
    duration: Duration(seconds: _phases.first.seconds),
  );

  /// The ring opening on a squeeze and closing on a release.
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );


  Phase get _phase => _phases[_index];

  @override
  void initState() {
    super.initState();
    _remaining = _phases.first.seconds;
    _start();
    _drain.forward(from: 0);
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (_paused || _finished) return;
    if (_remaining > 1) {
      setState(() => _remaining -= 1);
      // The last three seconds of a rest nudge the ring open once a second, so
      // the next squeeze can be felt coming without looking at the phone.
      if (_phase.kind == PhaseKind.rest && _remaining <= 3) {
        _breath.forward(from: 0.55);
      }
      return;
    }
    _advance();
  }

  void _advance() {
    if (_index >= _phases.length - 1) {
      _complete();
      return;
    }
    setState(() {
      _index += 1;
      _remaining = _phase.seconds;
    });
    _drain.duration = Duration(seconds: _phase.seconds);
    _drain.forward(from: 0);
    _breathTo(_phase.kind);
    _cue();
  }

  void _breathTo(PhaseKind kind) {
    switch (kind) {
      case PhaseKind.squeeze:
        _breath.forward();
      case PhaseKind.rest:
        _breath.reverse();
      case PhaseKind.prepare:
      case PhaseKind.done:
        _breath.value = 0;
    }
  }

  void _setPaused(bool paused) {
    setState(() => _paused = paused);
    if (paused) {
      _drain.stop();
      _breath.stop();
    } else {
      _drain.forward();
      _breathTo(_phase.kind);
    }
  }

  void _cue() {
    final sound = _state.audioCues;
    final vibrate = _state.vibrationCues;
    switch (_phase.kind) {
      case PhaseKind.squeeze:
        _cues.squeeze(sound: sound, vibrate: vibrate);
      case PhaseKind.rest:
        _cues.release(sound: sound, vibrate: vibrate);
      case PhaseKind.prepare:
      case PhaseKind.done:
        break;
    }
  }

  Future<void> _complete() async {
    _timer?.cancel();
    _drain.stop();
    _breath.stop();
    setState(() {
      _finished = true;
      _remaining = 0;
    });
    await _cues.done(
      sound: _state.audioCues,
      vibrate: _state.vibrationCues,
    );
    await ref.read(appProvider.notifier).completeSession(
          slot: widget.slot,
          holdSeconds: _plan.holdSeconds,
          contractions: _plan.contractions,
        );
  }

  Future<void> _confirmStop() async {
    final stop = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('stopConfirmTitle')),
        content: Text(context.tr('stopConfirmBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(context.tr('stopSession')),
          ),
        ],
      ),
    );
    if (stop == true && mounted) {
      _timer?.cancel();
      context.pop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _drain.dispose();
    _breath.dispose();
    _cues.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final total = _phases.length - 1;
    final progress = _finished ? 1.0 : (_index / (total == 0 ? 1 : total));

    return Scaffold(
      appBar: AppBar(
        title: Text([
          context.tr('sessionOne'),
          context.tr('sessionTwo'),
          context.tr('sessionThree'),
        ][widget.slot.clamp(0, 2)]),
        actions: [
          IconButton(
            tooltip: _state.audioCues ? context.tr('cueOn') : context.tr('cueOff'),
            icon: Icon(_state.audioCues
                ? Icons.volume_up_rounded
                : Icons.volume_off_rounded),
            onPressed: () =>
                ref.read(appProvider.notifier).setAudio(!_state.audioCues),
          ),
          IconButton(
            tooltip: context.tr('stopSession'),
            icon: const Icon(Icons.close_rounded),
            onPressed: _confirmStop,
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: AnimatedSwitcher(
            duration: Motion.d(context, Motion.base),
            child: _finished
                ? _doneView(theme, p)
                : _runningView(theme, p, progress, Motion.reduced(context)),
          ),
        ),
      ),
    );
  }

  Widget _runningView(
      ThemeData theme, AppPalette p, double progress, bool reduced) {
    final phase = _phase;
    final label = switch (phase.kind) {
      PhaseKind.prepare => context.tr('prepare'),
      PhaseKind.squeeze => context.tr('squeeze'),
      PhaseKind.rest => context.tr('relax'),
      PhaseKind.done => context.tr('done'),
    };
    final accent = phase.kind == PhaseKind.squeeze ? p.sea : p.sand;
    final counter = phase.flick > 0
        ? context.tr('quickFlicks')
        : '${context.d('${phase.contraction}')} ${context.tr('of')} ${context.d('${_plan.contractions}')}';

    // Tablet layout: the ring is sized against the shorter side of the screen
    // and the note and the buttons sit under it, in the same composition. The
    // phone layout is untouched - 320 is what it always was, and the width
    // there is the padded content width, which is exactly 320 on a 360pt phone.
    final media = MediaQuery.sizeOf(context);
    final wide = media.shortestSide >= 600;
    final ringSide = wide
        ? (media.width * 0.62 < media.height * 0.52
            ? media.width * 0.62
            : media.height * 0.52)
        : 320.0;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 560 : double.infinity),
        child: Column(
      mainAxisAlignment:
          wide ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: [
        const SizedBox(height: 6),
        Text(
          counter,
          style: theme.textTheme.labelMedium?.copyWith(
            color: p.inkSoft,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
        _ContractionDots(
          total: _plan.contractions,
          done: phase.contraction - (phase.kind == PhaseKind.squeeze ? 1 : 0),
          active: phase.kind == PhaseKind.squeeze || phase.kind == PhaseKind.rest
              ? phase.contraction
              : 0,
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: ringSide,
          height: ringSide,
          child: AnimatedBuilder(
            animation: Listenable.merge([_drain, _breath]),
            builder: (context, _) {
              final elapsed = reduced
                  ? (phase.seconds == 0
                      ? 0.0
                      : 1 - (_remaining / phase.seconds))
                  : _drain.value;
              return CustomPaint(
                painter: _HoldRing(
                  session: progress.clamp(0, 1),
                  phase: elapsed.clamp(0, 1),
                  breath: reduced ? 0 : _breath.value,
                  track: p.cardDeep,
                  sessionColor: p.sage,
                  phaseColor: accent,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: Motion.d(context, Motion.quick),
                        child: Text(
                          label,
                          key: ValueKey(label),
                          style: theme.textTheme.displayLarge?.copyWith(
                            fontSize: 40,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedSwitcher(
                        duration: Motion.d(context, Motion.quick),
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, -0.12),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: Text(
                          context.d('$_remaining'),
                          key: ValueKey(_remaining),
                          style: theme.textTheme.displayLarge?.copyWith(
                            fontSize: 64,
                            height: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr('seconds'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: p.inkSoft,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (wide) const SizedBox(height: 28) else const Spacer(),
        NoteLine(context.tr('eyesFree')),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: PressFeedback(
                child: OutlinedButton(
                  onPressed: () => _setPaused(!_paused),
                  child: Text(
                    _paused
                        ? context.tr('resumeLabel')
                        : context.tr('pauseLabel'),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextButton(
                onPressed: () => context.push('/disclaimer'),
                child: Text(context.tr('stopIfPain')),
              ),
            ),
          ],
        ),
      ],
        ),
      ),
    );
  }

  Widget _doneView(ThemeData theme, AppPalette p) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const _DoneFlourish(),
        const SizedBox(height: 18),
        Text(context.tr('sessionDoneTitle'),
            style: theme.textTheme.headlineMedium),
        const SizedBox(height: 10),
        Text(
          context.tr('sessionDoneSub', {
            'n': '${_plan.contractions}',
            'h': context.d('${_plan.holdSeconds} s'),
          }),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        if (_beginner) ...[
          NoteLine(context.tr('beginnerSessionNote')),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.push('/paywall?reason=week'),
            child: Text(context.tr('paySeeOptions')),
          ),
          const SizedBox(height: 12),
        ],
        PressFeedback(
          child: FilledButton(
            onPressed: () {
              // Natural break after a completed session: capped
              // interstitial, then the value-moment rating ask. Never
              // inside the session itself.
              final finished = ref.read(appProvider).sessions.length;
              context.pop();
              FullscreenAds.maybeShowInterstitial();
              ReviewPrompt.maybeAskAfterValueMoment(
                ref.read(prefsProvider),
                finishedSessions: finished,
              );
            },
            child: Text(context.tr('done')),
          ),
        ),
      ],
    );
  }
}

/// The reward: one ring opens out from the check and fades, once. No confetti.
class _DoneFlourish extends StatefulWidget {
  const _DoneFlourish();

  @override
  State<_DoneFlourish> createState() => _DoneFlourishState();
}

class _DoneFlourishState extends State<_DoneFlourish>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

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
    final p = AppPalette.of(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // Two rings leave the check, the second a beat behind the first, and
        // both fade as they open. One breath out, then still.
        Widget ring(double phase) {
          final open = Curves.easeOutCubic.transform(
            ((t - phase) / (1 - phase)).clamp(0.0, 1.0),
          );
          if (open <= 0 || open >= 1) return const SizedBox.shrink();
          return Opacity(
            opacity: (1 - open) * 0.8,
            child: Container(
              width: 66 + 78 * open,
              height: 66 + 78 * open,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.sage.withValues(alpha: 0.06),
                border: Border.all(color: p.sage, width: 3),
              ),
            ),
          );
        }

        final settle = Curves.easeOutBack.transform(t).clamp(0.0, 1.15);
        return SizedBox(
          width: 140,
          height: 140,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ring(0),
              ring(0.22),
              Transform.scale(
                scale: 0.4 + 0.6 * settle,
                child: Icon(Icons.check_circle_rounded, size: 64, color: p.sage),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Two rings: the session as it fills, and the hold draining inside it.
class _HoldRing extends CustomPainter {
  _HoldRing({
    required this.session,
    required this.phase,
    required this.track,
    required this.sessionColor,
    required this.phaseColor,
    this.breath = 0,
  });

  final double session;
  final double phase;
  final double breath;
  final Color track;
  final Color sessionColor;
  final Color phaseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final outer = size.width * 0.46;
    // The hold ring opens on a squeeze and closes on a release: the shape of
    // the thing the body is being asked to do.
    final inner = size.width * 0.34 * (1 + 0.055 * breath);

    // The session as a thin ring outside; the hold as a thick one inside, so
    // the thing the body is doing right now is the thing the eye lands on.
    canvas.drawCircle(
      centre,
      outer,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5,
    );
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: outer),
      -1.5708,
      6.2832 * session,
      false,
      Paint()
        ..color = sessionColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      centre,
      inner,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );
    canvas.drawArc(
      Rect.fromCircle(center: centre, radius: inner),
      -1.5708,
      6.2832 * (1 - phase),
      false,
      Paint()
        ..color = phaseColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _HoldRing old) =>
      old.session != session || old.phase != phase || old.breath != breath;
}

/// The contractions of the session as small bars: done, current, to come.
class _ContractionDots extends StatelessWidget {
  const _ContractionDots({
    required this.total,
    required this.done,
    required this.active,
  });

  final int total;
  final int done;
  final int active;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 1; i <= total; i++) ...[
          if (i > 1) const SizedBox(width: 4),
          AnimatedContainer(
            duration: Motion.d(context, Motion.base),
            curve: Motion.enter,
            width: 7,
            height: i == active ? 14 : 7,
            decoration: BoxDecoration(
              color: i < active
                  ? p.sea
                  : i == active
                      ? p.sand
                      : p.cardDeep,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ],
      ],
    );
  }
}
