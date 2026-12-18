import 'package:flutter_test/flutter_test.dart';
import 'package:pelvicfloortrainer/core/data/phases.dart';
import 'package:pelvicfloortrainer/core/data/programme.dart';
import 'package:pelvicfloortrainer/core/data/sources.dart';
import 'package:pelvicfloortrainer/core/l10n/strings.dart';

void main() {
  test('every week meets the published dose: at least 8 contractions', () {
    for (final plan in basePlan) {
      expect(plan.contractions >= 8, isTrue,
          reason: 'week ${plan.week} is below the NICE 1.4.5 dose');
      expect(plan.restSeconds >= plan.holdSeconds, isTrue,
          reason: 'week ${plan.week} rests less than it holds');
    }
  });

  test('the programme runs twelve weeks and holds never shorten', () {
    expect(basePlan.length, 12);
    for (var i = 1; i < basePlan.length; i++) {
      expect(basePlan[i].holdSeconds >= basePlan[i - 1].holdSeconds, isTrue);
      expect(basePlan[i].contractions >= basePlan[i - 1].contractions, isTrue);
    }
  });

  test('gentle paths cap the hold and drop the quick flicks', () {
    for (final path in [TrainingPath.prenatal, TrainingPath.postpartum]) {
      for (final week in [1, 6, 9, 12]) {
        final plan = planFor(path, week);
        expect(plan.holdSeconds <= 5, isTrue);
        expect(plan.quickFlicks, 0);
      }
    }
    expect(planFor(TrainingPath.women, 12).quickFlicks, greaterThan(0));
  });

  test('a session timeline matches the week it runs', () {
    final plan = planFor(TrainingPath.women, 3);
    final phases = buildPhases(plan);
    final squeezes =
        phases.where((p) => p.kind == PhaseKind.squeeze).length;
    expect(squeezes, plan.contractions);
    expect(phases.first.kind, PhaseKind.prepare);
    final total = phases.fold<int>(0, (a, p) => a + p.seconds);
    expect(total, plan.totalSeconds);
  });

  test('planned sessions count three a day and skip the recovery day', () {
    final start = DateTime(2026, 1, 1);
    expect(plannedSessions(start, start), 3);
    // Seven days: six training days plus one recovery day.
    expect(plannedSessions(start, DateTime(2026, 1, 7)), 18);
    expect(isRestDay(start, DateTime(2026, 1, 7)), isTrue);
    expect(isRestDay(start, DateTime(2026, 1, 8)), isFalse);
  });

  test('the week number never runs past twelve', () {
    final start = DateTime(2026, 1, 1);
    expect(weekFor(start, start), 1);
    expect(weekFor(start, DateTime(2026, 3, 1)), 9);
    expect(weekFor(start, DateTime(2027, 1, 1)), 12);
  });

  test('every language carries the same keys', () {
    final en = Strings.table['en']!.keys.toSet();
    for (final lang in ['ar', 'tr']) {
      final keys = Strings.table[lang]!.keys.toSet();
      expect(keys.difference(en).isEmpty, isTrue,
          reason: '$lang has keys English does not');
      expect(en.difference(keys).isEmpty, isTrue,
          reason: '$lang is missing ${en.difference(keys)}');
    }
  });

  test('the clinical quotes are verbatim and carry a link', () {
    final dose = sources.firstWhere((s) => s.id == 'nice-1-4-5');
    expect(
      dose.quote.contains(
          'at least 8 contractions performed 3 times per day'),
      isTrue,
    );
    final supervised = sources.firstWhere((s) => s.id == 'nice-1-4-4');
    expect(supervised.quote.contains('at least 3 months'), isTrue);
    for (final source in sources) {
      expect(source.url.startsWith('https://'), isTrue);
    }
  });
}
