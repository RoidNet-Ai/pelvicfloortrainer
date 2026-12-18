import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data/programme.dart';
import '../../core/l10n/strings.dart';
import '../../core/motion/motion.dart';
import '../../core/notifications/reminders.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';

/// Three steps: what this is, which path fits, when to train. Nothing else
/// before the first session.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  int _step = 0;
  TrainingPath _path = TrainingPath.women;
  late List<String> _times = ['08:00', '13:00', '19:00'];

  static const _languages = [
    ('en', 'English'),
    ('ar', 'العربية'),
    ('tr', 'Türkçe'),
  ];

  Future<void> _pickTime(int index) async {
    final parts = _times[index].split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 8,
        minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      _times = [..._times]..[index] = value;
    });
  }

  Future<void> _finish() async {
    final title = context.tr('appName');
    final body = context.tr('reminderBody');
    await ref.read(appProvider.notifier).finishOnboarding(
          path: _path,
          times: _times,
        );
    final granted = await Reminders.requestPermission();
    if (granted) {
      await Reminders.scheduleDaily(times: _times, title: title, body: body);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final state = ref.watch(appProvider);

    final pages = <Widget>[
      _welcome(theme, p, state),
      _pathStep(theme),
      _timesStep(theme),
    ];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('onboardingStep', {
                  'a': '${_step + 1}',
                  'b': '3',
                }),
                style: theme.textTheme.labelMedium?.copyWith(color: p.sea),
              ),
              const SizedBox(height: 10),
              Expanded(child: pages[_step]),
              Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _step -= 1),
                        child: Text(context.tr('back')),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () {
                        if (_step < 2) {
                          setState(() => _step += 1);
                        } else {
                          _finish();
                        }
                      },
                      child: Text(
                        _step < 2 ? context.tr('next') : context.tr('start'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _welcome(ThemeData theme, AppPalette p, AppState state) {
    return ListView(
      children: [
        const SizedBox(height: 2),
        // The one picture in the app, and it breathes: the body at rest is the
        // first thing this app asks anyone to do.
        Breathing(
          amplitude: 0.02,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              'assets/art/onboarding.png',
              height: 156,
              width: double.infinity,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.30),
            ),
          ),
        ),
        const SizedBox(height: 10),
        EnterFade(
          index: 0,
          child: Text(context.tr('welcomeTitle'),
              style: theme.textTheme.displayLarge?.copyWith(fontSize: 34)),
        ),
        const SizedBox(height: 14),
        EnterFade(
          index: 1,
          child: Text(context.tr('welcomeSub'), style: theme.textTheme.bodyLarge),
        ),
        const SizedBox(height: 22),
        for (final (i, key) in ['welcomeB1', 'welcomeB2', 'welcomeB3'].indexed)
          EnterFade(
            index: 2 + i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.check_circle_rounded, size: 20, color: p.sea),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(context.tr(key),
                        style: theme.textTheme.bodyLarge),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text(context.tr('languageLabel'),
            style: theme.textTheme.titleMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final (code, label) in _languages)
              ChoiceChip(
                label: Text(label),
                selected: state.localeCode == code,
                onSelected: (_) =>
                    ref.read(appProvider.notifier).setLocale(code),
              ),
          ],
        ),
      ],
    );
  }

  Widget _pathStep(ThemeData theme) {
    return ListView(
      children: [
        Text(context.tr('choosePath'), style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(context.tr('choosePathSub'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 18),
        for (final path in TrainingPath.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ChoiceCard(
              title: context.tr(_pathTitleKey(path)),
              subtitle: context.tr(_pathSubKey(path)),
              selected: _path == path,
              onTap: () => setState(() => _path = path),
            ),
          ),
      ],
    );
  }

  Widget _timesStep(ThemeData theme) {
    final p = AppPalette.of(context);
    return ListView(
      children: [
        Text(context.tr('chooseTimes'), style: theme.textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(context.tr('chooseTimesSub'), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 18),
        for (var i = 0; i < _times.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              onTap: () => _pickTime(i),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.line),
                ),
                child: Row(
                  children: [
                    Icon(Icons.alarm_rounded, color: p.sea, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        [
                          context.tr('sessionOne'),
                          context.tr('sessionTwo'),
                          context.tr('sessionThree'),
                        ][i],
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                    Text(context.d(_times[i]),
                        style: theme.textTheme.titleMedium),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        NoteLine(context.tr('timesNote')),
      ],
    );
  }

  String _pathTitleKey(TrainingPath path) => switch (path) {
        TrainingPath.men => 'pathMen',
        TrainingPath.women => 'pathWomen',
        TrainingPath.prenatal => 'pathPrenatal',
        TrainingPath.postpartum => 'pathPostpartum',
      };

  String _pathSubKey(TrainingPath path) => switch (path) {
        TrainingPath.men => 'pathMenSub',
        TrainingPath.women => 'pathWomenSub',
        TrainingPath.prenatal => 'pathPrenatalSub',
        TrainingPath.postpartum => 'pathPostpartumSub',
      };
}
