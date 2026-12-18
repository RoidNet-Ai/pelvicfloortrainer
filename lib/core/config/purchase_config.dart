/// What this app sells, read at build time and never written into the source.
///
/// The programme's first two weeks, the symptom log and the red-flag screen are
/// free. One subscription carries the rest of the twelve weeks, the report a
/// physio can read, and no ads; a one-off lifetime purchase does the same and
/// never expires. Nothing that is free today becomes paid, and no session ever
/// carries an ad.
///
/// Prices are never in this file. The paywall asks the store for the product
/// and shows the store's own localized price, so the app cannot disagree with
/// the listing.
class PurchaseConfig {
  const PurchaseConfig._();

  static const String monthlyId = String.fromEnvironment('PELVIC_SUB_MONTHLY');
  static const String yearlyId = String.fromEnvironment('PELVIC_SUB_YEARLY');
  static const String lifetimeId = String.fromEnvironment('PELVIC_LIFETIME');

  /// True when the build knows at least one product. An empty build sells
  /// nothing and the paywall says so instead of pretending.
  static bool get enabled =>
      monthlyId.isNotEmpty || yearlyId.isNotEmpty || lifetimeId.isNotEmpty;
}
