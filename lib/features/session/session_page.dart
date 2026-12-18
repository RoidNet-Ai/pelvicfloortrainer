import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/phases.dart';
import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/state/app_state.dart';
import '../../core/state/cues.dart';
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

class _SessionPageState extends ConsumerState<SessionPage> {
  late final AppState _state = ref.read(appProvider);
  late final WeekPlan _plan = _state.planOn(DateTime.now());
  late final List<Phase> _phases = buildPhases(_plan);
  late final Cues _cues = widget.cues ?? Cues();

  Timer? _timer;
  int _index = 0;
  int _remaining = 0;
  bool _paused = false;
  bool _finished = false;

  Phase get _phase => _phases[_index];

  @override
  void initState() {
    super.initState();
    _remaining = _phases.first.seconds;
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (_paused || _finished) return;
    if (_remaining > 1) {
      setState(() => _remaining -= 1);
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
    _cue();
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
          child: _finished ? _doneView(theme, p) : _runningView(theme, p, progress),
        ),
      ),
    );
  }

  Widget _runningView(ThemeData theme, AppPalette p, double progress) {
    final phase = _phase;
    final label = switch (phase.kind) {
      PhaseKind.prepare => context.tr('prepare'),
      PhaseKind.squeeze => context.tr('squeeze'),
      PhaseKind.rest => context.tr('relax'),
      PhaseKind.done => context.tr('done'),
    };
    final accent = phase.kind == PhaseKind.squeeze ? p.sea : p.sand;
    final phaseProgress =
        phase.seconds == 0 ? 0.0 : 1 - (_remaining / phase.seconds);
    final counter = phase.flick > 0
        ? context.tr('quickFlicks')
        : '${context.d('${phase.contraction}')} / ${context.d('${_plan.contractions}')}';

    return Column(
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
          height: 320,
          child: CustomPaint(
            painter: _HoldRing(
              session: progress.clamp(0, 1),
              phase: phaseProgress.clamp(0, 1),
              track: p.cardDeep,
              sessionColor: p.sage,
              phaseColor: accent,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontSize: 40,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.d('$_remaining'),
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontSize: 64,
                      height: 1.0,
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
          ),
        ),
        const Spacer(),
        NoteLine(context.tr('eyesFree')),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _paused = !_paused),
                child: Text(
                  _paused ? context.tr('resumeLabel') : context.tr('pauseLabel'),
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
    );
  }

  Widget _doneView(ThemeData theme, AppPalette p) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.check_circle_rounded, size: 64, color: p.sage),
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
        FilledButton(
          onPressed: () => context.pop(),
          child: Text(context.tr('done')),
        ),
      ],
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
  });

  final double session;
  final double phase;
  final Color track;
  final Color sessionColor;
  final Color phaseColor;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height / 2);
    final outer = size.width * 0.46;
    final inner = size.width * 0.34;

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
      6.2832 * phase,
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
      old.session != session || old.phase != phase;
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
          Container(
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
