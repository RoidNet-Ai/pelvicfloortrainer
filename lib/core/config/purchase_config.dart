/// The one thing this app sells, if it ever sells anything: the Clinician Pack.
/// The programme itself stays free, with no account and no cloud, so nothing
/// here can take anything away from a person who never pays.
///
/// Product ids arrive from the build, like the ad ids, and an empty build is a
/// build with nothing to buy, which is what ships today.
class PurchaseConfig {
  const PurchaseConfig._();

  /// One-time purchase: the 12-week report as a clean printable PDF, the
  /// symptom chart over time, and the extra programme variants.
  static const String clinicianPackId =
      String.fromEnvironment('PELVIC_CLINICIAN_PACK_ID');

  static bool get enabled => clinicianPackId.isNotEmpty;
}
