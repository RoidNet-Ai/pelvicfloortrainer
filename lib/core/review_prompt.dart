import 'dart:async';

import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Store rating prompt (owner rule 2026-12-18, all apps).
///
/// Asked only after a real value moment (a finished session), never at
/// first open, never at launch, never during a task. At most once per
/// 90 days and at most 3 times ever; the counters are persisted before
/// requesting so a crash cannot re-ask. No incentives and no
/// satisfaction pre-screening. The official in-app review UI is tried
/// first with a 3-second timeout; if it does not respond we skip
/// silently (the manual settings rate button opens the store page).
/// It never blocks or covers the app.
class ReviewPrompt {
  ReviewPrompt._();

  static const int maxAsks = 3;

  /// A value moment worth asking about: at least this many finished
  /// sessions, so the first session stays ad-free at its end.
  static const int minFinishedSessions = 3;
  static const Duration minInterval = Duration(days: 90);
  static const Duration timeout = Duration(seconds: 3);

  static const String _countKey = 'review_ask_count';
  static const String _lastKey = 'review_last_ask_ms';

  /// Pure eligibility, unit-tested: under the cap and past the interval.
  static bool eligible({
    required int askCount,
    required DateTime? lastAsk,
    required DateTime now,
    int finishedSessions = minFinishedSessions,
  }) {
    if (finishedSessions < minFinishedSessions) return false;
    if (askCount >= maxAsks) return false;
    if (lastAsk != null && now.difference(lastAsk) < minInterval) {
      return false;
    }
    return true;
  }

  /// Call only from a value moment while that screen is still current.
  /// Fire-and-forget safe: every failure is silent.
  static Future<bool> maybeAskAfterValueMoment(
    SharedPreferences prefs, {
    required int finishedSessions,
  }) async {
    try {
      final count = prefs.getInt(_countKey) ?? 0;
      final lastMs = prefs.getInt(_lastKey);
      final lastAsk = lastMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(lastMs);
      final now = DateTime.now();
      if (!eligible(
          askCount: count,
          lastAsk: lastAsk,
          now: now,
          finishedSessions: finishedSessions)) {
        return false;
      }
      // Persist before requesting, so we never ask twice by accident.
      await prefs.setInt(_countKey, count + 1);
      await prefs.setInt(_lastKey, now.millisecondsSinceEpoch);
      final review = InAppReview.instance;
      final available = await review.isAvailable().timeout(timeout);
      if (!available) return false;
      await review.requestReview().timeout(timeout);
      return true;
    } catch (_) {
      // Silent skip: rating must never disturb the user.
      return false;
    }
  }
}
