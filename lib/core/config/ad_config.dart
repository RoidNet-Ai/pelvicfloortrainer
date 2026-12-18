/// Ad configuration, read at build time and never written into the source.
///
/// Nothing in this file turns ads on. It exists so that when the owner decides
/// the app carries them, the ids arrive from the build (CI values, or
/// `--dart-define` locally) instead of being pasted into the repo, and so that
/// a build with no ids is a build with no ads, which is what ships today.
///
/// The app's own promise, in his words and in the store copy, is the whole
/// programme free with no ads, no account and no cloud. Until he says
/// otherwise, [AdsConfig.enabled] stays false because no ids are supplied.
class AdsConfig {
  const AdsConfig._();

  /// Android application id for AdMob, e.g. ca-app-pub-0000000000000000~0000000000.
  static const String androidAppId =
      String.fromEnvironment('ADMOB_APP_ID_ANDROID');

  /// Banner on the 12-week report screen. Never on the session screen: a person
  /// mid-contraction is not a place to sell anything.
  static const String reportBannerUnit =
      String.fromEnvironment('ADMOB_REPORT_BANNER');

  /// Banner on the symptom log screen.
  static const String logBannerUnit = String.fromEnvironment('ADMOB_LOG_BANNER');

  /// Ads only exist when the build actually supplied ids. An empty build is an
  /// ad-free build, which is the default and the current promise.
  static bool get enabled =>
      androidAppId.isNotEmpty &&
      (reportBannerUnit.isNotEmpty || logBannerUnit.isNotEmpty);

  /// Where an ad may appear. The session screen is deliberately not in this
  /// list, and never will be.
  static const List<String> allowedScreens = ['report', 'log'];

  /// Google's consent flow has to run before any request is made, and it needs
  /// a privacy policy URL that covers health data. We do not have one yet, so
  /// this stays false until that exists.
  static const bool consentPolicyReady = false;
}
