// The programme: twelve weeks, three sessions a day, holds that lengthen.
// The dose is not a suggestion here, it is the shape of the app.

enum TrainingPath { men, women, prenatal, postpartum }

extension TrainingPathX on TrainingPath {
  String get id => name;

  static TrainingPath fromId(String? id) => TrainingPath.values.firstWhere(
        (p) => p.name == id,
        orElse: () => TrainingPath.women,
      );

  /// Prenatal and postpartum paths cap the hold and drop the quick flicks:
  /// the muscle is under different load and the cautions differ.
  bool get gentle =>
      this == TrainingPath.prenatal || this == TrainingPath.postpartum;
}

class WeekPlan {
  const WeekPlan({
    required this.week,
    required this.contractions,
    required this.holdSeconds,
    required this.restSeconds,
    required this.quickFlicks,
  });

  final int week;
  final int contractions;
  final int holdSeconds;
  final int restSeconds;

  /// Fast contractions after the slow holds, from week 11 on.
  final int quickFlicks;

  /// Seconds a full session takes, including the five-second preparation.
  int get totalSeconds =>
      5 + contractions * (holdSeconds + restSeconds) + quickFlicks * 3;

  WeekPlan copyWith({int? contractions, int? holdSeconds, int? restSeconds, int? quickFlicks}) =>
      WeekPlan(
        week: week,
        contractions: contractions ?? this.contractions,
        holdSeconds: holdSeconds ?? this.holdSeconds,
        restSeconds: restSeconds ?? this.restSeconds,
        quickFlicks: quickFlicks ?? this.quickFlicks,
      );
}

/// The published progression. Rest is at least twice the hold, which is the
/// usual clinical instruction: the muscle has to recover between contractions.
const List<WeekPlan> basePlan = [
  WeekPlan(week: 1, contractions: 8, holdSeconds: 3, restSeconds: 6, quickFlicks: 0),
  WeekPlan(week: 2, contractions: 8, holdSeconds: 4, restSeconds: 8, quickFlicks: 0),
  WeekPlan(week: 3, contractions: 8, holdSeconds: 5, restSeconds: 10, quickFlicks: 0),
  WeekPlan(week: 4, contractions: 10, holdSeconds: 5, restSeconds: 10, quickFlicks: 0),
  WeekPlan(week: 5, contractions: 10, holdSeconds: 6, restSeconds: 12, quickFlicks: 0),
  WeekPlan(week: 6, contractions: 10, holdSeconds: 7, restSeconds: 14, quickFlicks: 0),
  WeekPlan(week: 7, contractions: 10, holdSeconds: 8, restSeconds: 16, quickFlicks: 0),
  WeekPlan(week: 8, contractions: 12, holdSeconds: 8, restSeconds: 16, quickFlicks: 0),
  WeekPlan(week: 9, contractions: 12, holdSeconds: 10, restSeconds: 20, quickFlicks: 0),
  WeekPlan(week: 10, contractions: 12, holdSeconds: 10, restSeconds: 20, quickFlicks: 0),
  WeekPlan(week: 11, contractions: 12, holdSeconds: 10, restSeconds: 20, quickFlicks: 5),
  WeekPlan(week: 12, contractions: 12, holdSeconds: 10, restSeconds: 20, quickFlicks: 5),
];

/// The plan as the chosen path runs it.
WeekPlan planFor(TrainingPath path, int week) {
  final base = basePlan[(week.clamp(1, 12)) - 1];
  if (!path.gentle) return base;
  return base.copyWith(
    holdSeconds: base.holdSeconds > 5 ? 5 : base.holdSeconds,
    restSeconds: base.holdSeconds > 5 ? 10 : base.restSeconds,
    quickFlicks: 0,
  );
}

const int sessionsPerDay = 3;
const int programmeWeeks = 12;

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDay(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return DateTime(2000);
  return DateTime(
    int.tryParse(parts[0]) ?? 2000,
    int.tryParse(parts[1]) ?? 1,
    int.tryParse(parts[2]) ?? 1,
  );
}

int daysBetween(DateTime a, DateTime b) {
  final da = DateTime(a.year, a.month, a.day);
  final db = DateTime(b.year, b.month, b.day);
  return db.difference(da).inDays;
}

/// Which week of the twelve the person is in today. Capped at 12: the
/// programme does not silently become a thirteen-week one.
int weekFor(DateTime start, DateTime today) {
  final days = daysBetween(start, today);
  if (days < 0) return 1;
  return (days ~/ 7 + 1).clamp(1, programmeWeeks);
}

/// One recovery day a week, the seventh. A day the person may still train
/// on, so it is a suggestion and never a lock.
bool isRestDay(DateTime start, DateTime day) {
  final days = daysBetween(start, day);
  if (days < 0) return false;
  return days % 7 == 6;
}

/// Sessions the programme has asked for since the start date, up to today.
int plannedSessions(DateTime start, DateTime today) {
  final days = daysBetween(start, today);
  if (days < 0) return 0;
  var planned = 0;
  for (var i = 0; i <= days; i++) {
    final day = DateTime(start.year, start.month, start.day)
        .add(Duration(days: i));
    if (isRestDay(start, day)) continue;
    planned += sessionsPerDay;
  }
  return planned;
}
