import 'programme.dart';

enum PhaseKind { prepare, squeeze, rest, done }

/// One step of a session: what to do, and for how long.
class Phase {
  const Phase(this.kind, this.seconds, {this.contraction = 0, this.flick = 0});
  final PhaseKind kind;
  final int seconds;
  final int contraction;
  final int flick;
}

/// The timeline of a whole session, so the screen, the tone and the buzz all
/// read from one list and can never disagree.
List<Phase> buildPhases(WeekPlan plan) {
  final phases = <Phase>[const Phase(PhaseKind.prepare, 5)];
  for (var i = 1; i <= plan.contractions; i++) {
    phases.add(Phase(PhaseKind.squeeze, plan.holdSeconds, contraction: i));
    phases.add(Phase(PhaseKind.rest, plan.restSeconds, contraction: i));
  }
  for (var i = 1; i <= plan.quickFlicks; i++) {
    phases.add(Phase(PhaseKind.squeeze, 1, flick: i));
    phases.add(Phase(PhaseKind.rest, 1, flick: i));
  }
  return phases;
}
