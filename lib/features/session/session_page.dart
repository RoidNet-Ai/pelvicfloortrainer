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
  const SessionPage({super.key, required this.slot});
  final int slot;

  @override
  ConsumerState<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends ConsumerState<SessionPage> {
  late final AppState _state = ref.read(appProvider);
  late final WeekPlan _plan = _state.planOn(DateTime.now());
  late final List<Phase> _phases = buildPhases(_plan);
  late final Cues _cues = Cues();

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
        title: Text(context.tr('sessionTitle')),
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
    final counter = phase.flick > 0
        ? '${context.tr('quickFlicks')} ${context.d('${phase.flick}/${_plan.quickFlicks}')}'
        : '${context.d('${phase.contraction}')} / ${context.d('${_plan.contractions}')}';

    return Column(
      children: [
        const SizedBox(height: 8),
        Text(counter, style: theme.textTheme.titleMedium),
        const Spacer(),
        SizedBox(
          width: 260,
          height: 260,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 260,
                height: 260,
                child: CircularProgressIndicator(
                  value: progress.clamp(0, 1),
                  strokeWidth: 10,
                  backgroundColor: p.cardDeep,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: accent,
                      fontSize: 34,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.d('$_remaining'),
                    style: theme.textTheme.displayLarge?.copyWith(fontSize: 56),
                  ),
                  Text(context.tr('seconds'),
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ),
        const Spacer(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            Pill('${context.tr('contractionsLabel')} ${context.d('${_plan.contractions}')}'),
            Pill('${context.tr('holdLabel')} ${context.d('${_plan.holdSeconds} s')}'),
            Pill('${context.tr('restLabel')} ${context.d('${_plan.restSeconds} s')}'),
          ],
        ),
        const SizedBox(height: 14),
        NoteLine(context.tr('eyesFree')),
        const SizedBox(height: 14),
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
