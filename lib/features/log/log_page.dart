import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/art/art.dart';
import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// The symptom log: leaks, pads, urgency and pain, beside the reps. This is
/// the half of progress a rep counter cannot show, and the first thing a
/// physio asks to see.
class LogPage extends ConsumerStatefulWidget {
  const LogPage({super.key});

  @override
  ConsumerState<LogPage> createState() => _LogPageState();
}

class _LogPageState extends ConsumerState<LogPage> {
  int _leaks = 0;
  int _pads = 0;
  int _urgency = 0;
  int _pain = 0;
  final _note = TextEditingController();
  bool _loaded = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _load(AppState state) {
    if (_loaded) return;
    final today = state.logFor(dayKey(DateTime.now()));
    if (today != null) {
      _leaks = today.leaks;
      _pads = today.pads;
      _urgency = today.urgency;
      _pain = today.pain;
      _note.text = today.note;
    }
    _loaded = true;
  }

  /// The last fourteen days, oldest first, true where a day has an entry.
  List<bool> _lastFourteen(AppState state) {
    final today = DateTime.now();
    return [
      for (var i = 13; i >= 0; i--)
        state.logFor(dayKey(today.subtract(Duration(days: i)))) != null,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    _load(state);
    final logs = state.logsNewestFirst;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('logTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Live(
            child: DayStripArt(logged: _lastFourteen(ref.watch(appProvider))),
          ),
          const SizedBox(height: 10),
          Text(
            context.tr('todayLabel').toUpperCase(),
            style: theme.textTheme.labelMedium?.copyWith(
              color: p.sea,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Text(context.tr('logSub'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          TrendArt(
            values: logs.reversed.map((e) => e.leaks).toList(),
          ),
          const SizedBox(height: 16),
          SectionCard(
            child: Column(
              children: [
                _scale(
                  label: context.tr('leaks'),
                  values: [
                    context.tr('leaksNone'),
                    context.tr('leaksOne'),
                    context.tr('leaksTwo'),
                    context.tr('leaksThree'),
                  ],
                  selected: _leaks,
                  onPick: (v) => setState(() => _leaks = v),
                ),
                const SizedBox(height: 12),
                _scale(
                  label: context.tr('pads'),
                  values: [
                    context.tr('padsNone'),
                    context.tr('padsOne'),
                    context.tr('padsTwo'),
                    context.tr('padsThree'),
                  ],
                  selected: _pads,
                  onPick: (v) => setState(() => _pads = v),
                ),
                const SizedBox(height: 12),
                _scale(
                  label: context.tr('urgency'),
                  values: [
                    context.tr('scaleNone'),
                    context.tr('scaleMild'),
                    context.tr('scaleModerate'),
                    context.tr('scaleSevere'),
                  ],
                  selected: _urgency,
                  onPick: (v) => setState(() => _urgency = v),
                ),
                const SizedBox(height: 12),
                _scale(
                  label: context.tr('pain'),
                  values: [
                    context.tr('scaleNone'),
                    context.tr('scaleMild'),
                    context.tr('scaleModerate'),
                    context.tr('scaleSevere'),
                  ],
                  selected: _pain,
                  onPick: (v) => setState(() => _pain = v),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _note,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: context.tr('noteLabel'),
                  ),
                ),
                const SizedBox(height: 14),
                PressFeedback(
                  child: FilledButton(
                    onPressed: () async {
                      await ref.read(appProvider.notifier).saveLog(
                            leaks: _leaks,
                            pads: _pads,
                            urgency: _urgency,
                            pain: _pain,
                            note: _note.text.trim(),
                          );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.tr('logSaved'))),
                      );
                    },
                    child: Text(context.tr('saveLog')),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(context.tr('history'), style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (logs.isEmpty)
            NoteLine(context.tr('noLogs'))
          else
            for (final (i, entry) in logs.take(14).indexed)
              EnterFade(
                index: i,
                child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.line),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(context.d(entry.day),
                          style: theme.textTheme.bodyMedium),
                    ),
                    Expanded(
                      child: Text(
                        '${context.tr('leaks')} ${context.d('${entry.leaks}')}'
                        ' · ${context.tr('pads')} ${context.d('${entry.pads}')}'
                        ' · ${context.tr('urgency')} ${context.d('${entry.urgency}')}'
                        ' · ${context.tr('pain')} ${context.d('${entry.pain}')}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                ),
              ),
          if (logs.length >= 2) ...[
            const SizedBox(height: 8),
            NoteLine(
              '${context.tr('trend')}: ${context.tr('firstTwoWeeks')} '
              '${context.d(logs.last.leaks.toString())} → ${context.tr('lastTwoWeeks')} '
              '${context.d(logs.first.leaks.toString())}',
            ),
          ],
        ],
      ),
    );
  }

  Widget _scale({
    required String label,
    required List<String> values,
    required int selected,
    required ValueChanged<int> onPick,
  }) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: InkWell(
                  onTap: () => onPick(i),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected == i ? p.sea : p.cardDeep,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected == i ? p.sea : p.line,
                      ),
                    ),
                    child: Text(
                      values[i],
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: selected == i ? p.onSeaLight : p.ink,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
