import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../billing/billing.dart';
import 'app_state.dart';

/// What this phone is allowed to open (owner decision 2026-12-19).
///
/// Free forever, generous on purpose: weeks 1 and 2 of the programme, a
/// daily beginner session after that, reminders, the symptom log, the
/// stop-if-it-hurts screen and basic progress. Pro (any subscription or
/// the lifetime purchase) opens weeks 3-12 and the 12-week report and
/// removes every ad. A rewarded ad opens one more week for 7 days.
///
/// Fail-closed: if RevenueCat cannot be reached, free stays open and
/// paid stays locked unless a cached entitlement says otherwise.
enum Tier { free, subscriber, lifetime }

const int freeWeeks = 2;

/// The week a rewarded ad opened, and until when. Null when none.
class RewardedWeek {
  const RewardedWeek(this.week, this.until);
  final int week;
  final DateTime until;

  bool activeOn(DateTime now) => now.isBefore(until);
}

bool weekUnlocked(Tier tier, int week,
        {RewardedWeek? rewarded, DateTime? now}) =>
    week <= freeWeeks ||
    tier != Tier.free ||
    (rewarded != null &&
        rewarded.week == week &&
        rewarded.activeOn(now ?? DateTime.now()));

bool reportUnlocked(Tier tier) => tier != Tier.free;

/// The first locked week a rewarded ad would open, or null for Pro.
int? nextRewardedWeek(Tier tier, RewardedWeek? rewarded, DateTime now) {
  if (tier != Tier.free) return null;
  var week = freeWeeks + 1;
  if (rewarded != null && rewarded.activeOn(now)) {
    week = rewarded.week + 1;
  }
  return week <= 12 ? week : null;
}

class RewardedWeekNotifier extends Notifier<RewardedWeek?> {
  static const String _weekKey = 'pft_rewarded_week_v1';
  static const String _untilKey = 'pft_rewarded_until_v1';

  @override
  RewardedWeek? build() {
    final prefs = ref.read(prefsProvider);
    final week = prefs.getInt(_weekKey);
    final untilMs = prefs.getInt(_untilKey);
    if (week == null || untilMs == null) return null;
    return RewardedWeek(
        week, DateTime.fromMillisecondsSinceEpoch(untilMs));
  }

  Future<void> grant(int week) async {
    final until = DateTime.now().add(const Duration(days: 7));
    state = RewardedWeek(week, until);
    final prefs = ref.read(prefsProvider);
    await prefs.setInt(_weekKey, week);
    await prefs.setInt(_untilKey, until.millisecondsSinceEpoch);
  }
}

final rewardedWeekProvider =
    NotifierProvider<RewardedWeekNotifier, RewardedWeek?>(
        RewardedWeekNotifier.new);

/// Tier follows the RevenueCat entitlement; there is no local switch a
/// build can flip to unlock paid content.
final entitlementsProvider = Provider<Tier>((ref) {
  final billing = ref.watch(billingProvider);
  if (!billing.pro) return Tier.free;
  return billing.lifetime ? Tier.lifetime : Tier.subscriber;
});
