import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_state.dart';

/// What this phone is allowed to open. Kept deliberately small: a free tier,
/// a subscription, and the one-off purchase that never expires.
enum Tier { free, subscriber, lifetime }

const int freeWeeks = 2;

bool weekUnlocked(Tier tier, int week) => week <= freeWeeks || tier != Tier.free;

bool reportUnlocked(Tier tier) => tier != Tier.free;

class EntitlementsNotifier extends Notifier<Tier> {
  static const String _key = 'pft_tier_v1';

  @override
  Tier build() {
    final raw = ref.read(prefsProvider).getString(_key);
    for (final tier in Tier.values) {
      if (tier.name == raw) return tier;
    }
    return Tier.free;
  }

  Future<void> set(Tier tier) async {
    state = tier;
    await ref.read(prefsProvider).setString(_key, tier.name);
  }
}

final entitlementsProvider =
    NotifierProvider<EntitlementsNotifier, Tier>(EntitlementsNotifier.new);
