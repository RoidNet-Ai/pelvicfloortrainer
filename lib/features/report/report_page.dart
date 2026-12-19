import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/art/art.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/report/report_pdf.dart';
import '../../core/state/app_state.dart';
import '../../core/state/entitlements.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// The twelve-week record: adherence, the holds reached, and the symptom log
/// beside them. Built to be handed to a pelvic health physiotherapist.
class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key});

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  bool _busy = false;

  Future<void> _export(AppState state) async {
    setState(() => _busy = true);
    final failedLabel = context.tr('reportFailed');
    final subject = context.tr('reportTitle');
    final now = DateTime.now();
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final numbers = numbersFor(state, now);
    final labels = {
      'title': context.tr('reportTitle'),
      'generated': context.tr('generatedOn'),
      'intro': context.tr('reportIntro'),
      'numbers': context.tr('adherence'),
      'adherence': context.tr('adherence'),
      'sessionsDone': context.tr('sessionsDone'),
      'sessionsPlanned': context.tr('sessionsPlanned'),
      'bestHold': context.tr('bestHold'),
      'weeksCompleted': context.tr('weeksCompleted'),
      'symptoms': context.tr('symptoms'),
      'firstTwoWeeks': context.tr('firstTwoWeeks'),
      'lastTwoWeeks': context.tr('lastTwoWeeks'),
      'leaks': context.tr('leaks'),
      'pads': context.tr('pads'),
      'daysLogged': context.tr('daysLogged'),
      'physioNote': context.tr('physioNote'),
      'disclaimer': context.tr('sourcesDisclaimer'),
    };
    try {
      final bytes = await buildReportPdf(
        numbers: numbers,
        labels: labels,
        rtl: arabic,
        now: now,
      );
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/pelvic-floor-report.pdf');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: subject,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$failedLabel $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);
    final now = DateTime.now();
    final numbers = numbersFor(state, now);

    if (!reportUnlocked(ref.watch(entitlementsProvider))) {
      return Scaffold(
        appBar: AppBar(title: Text(context.tr('reportTitle'))),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            const Live(
              child: WeeksGateArt(free: freeWeeks, currentWeek: 3),
            ),
            const SizedBox(height: 18),
            Text(context.tr('payLockedReport'),
                style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(context.tr('reportSub'), style: theme.textTheme.bodyMedium),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => context.push('/paywall?reason=report'),
              child: Text(context.tr('paySeeOptions')),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('reportTitle'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          Text(
            context.tr('reportSub'),
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 6),
          Text(context.tr('reportIntro'), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          EnterFade(
            index: 1,
            child: SectionCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: '${(numbers.adherence * 100).round()}%',
                        count: numbers.adherence * 100,
                        format: (v) => '${v.round()}%',
                        label: context.tr('adherence'),
                        accent: p.sage,
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: context.d('${numbers.sessionsDone}'),
                        count: numbers.sessionsDone.toDouble(),
                        format: (v) => context.d('${v.round()}'),
                        label: context.tr('sessionsDone'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: context.d('${numbers.sessionsPlanned}'),
                        count: numbers.sessionsPlanned.toDouble(),
                        format: (v) => context.d('${v.round()}'),
                        label: context.tr('sessionsPlanned'),
                        accent: p.inkSoft,
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: numbers.bestHold == 0
                            ? '-'
                            : context.d('${numbers.bestHold} s'),
                        count: numbers.bestHold.toDouble(),
                        format: (v) => v.round() == 0
                            ? '-'
                            : context.d('${v.round()} s'),
                        label: context.tr('bestHold'),
                        accent: p.sand,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        value: context.d('${numbers.weeksDone}/12'),
                        count: numbers.weeksDone.toDouble(),
                        format: (v) => context.d('${v.round()}/12'),
                        label: context.tr('weeksCompleted'),
                      ),
                    ),
                    Expanded(
                      child: StatTile(
                        value: context.d('${numbers.logDays}'),
                        count: numbers.logDays.toDouble(),
                        format: (v) => context.d('${v.round()}'),
                        label: context.tr('daysLogged'),
                        accent: p.sage,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
          const SizedBox(height: 16),
          EnterFade(
            index: 2,
            child: SectionCard(
            title: context.tr('symptoms'),
            child: Column(
              children: [
                _line(context, context.tr('firstTwoWeeks'),
                    numbers.firstLeaks, numbers.firstPads, p.inkSoft),
                const SizedBox(height: 8),
                _line(context, context.tr('lastTwoWeeks'), numbers.lastLeaks,
                    numbers.lastPads, p.sea),
              ],
            ),
            ),
          ),
          const SizedBox(height: 16),
          PressFeedback(
            child: FilledButton(
              onPressed: _busy || numbers.sessionsDone == 0
                  ? null
                  : () => _export(state),
              child: _busy
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(context.tr('exportPdf')),
            ),
          ),
          const SizedBox(height: 10),
          NoteLine(
            numbers.sessionsDone == 0
                ? context.tr('reportEmpty')
                : context.tr('physioNote'),
          ),
        ],
      ),
    );
  }

  Widget _line(BuildContext context, String label, double leaks, double pads,
      Color color) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: theme.textTheme.bodyMedium),
        ),
        Expanded(
          child: Text(
            '${context.tr('leaksShort')} ${context.d(leaks.toStringAsFixed(1))}'
            ' · ${context.tr('padsShort')} ${context.d(pads.toStringAsFixed(1))}',
            style: theme.textTheme.titleMedium?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
