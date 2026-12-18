import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sources.dart';

/// The country the phone says it is in, when that is a country whose authority
/// has actually been read. Everything else falls back to "Elsewhere", which
/// claims nothing on that country's behalf.
String deviceCountryCode() {
  for (final locale in PlatformDispatcher.instance.locales) {
    final code = locale.countryCode;
    if (code != null && code.isNotEmpty) {
      final upper = code.toUpperCase();
      for (final profile in countryProfiles) {
        if (profile.code == upper) return upper;
      }
      return 'XX';
    }
  }
  return 'XX';
}

/// The country the app follows. Seeded from the device, changeable on the
/// sources screen so a traveller can see the authority where they are.
class CountryNotifier extends Notifier<String> {
  @override
  String build() => deviceCountryCode();

  void choose(String code) => state = code;
}

final countryProvider =
    NotifierProvider<CountryNotifier, String>(CountryNotifier.new);
