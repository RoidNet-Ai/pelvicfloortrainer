import 'package:flutter/foundation.dart';

/// The AdMob identifiers this app is wired to (owner decision 2026-12-19).
///
/// Health-safe placements only: never inside a session, never in the
/// symptom log. Banner above the compact bottom bar outside the session
/// and log (collapses when unfilled), interstitial after a completed
/// session (capped), app-open on warm resume only, native labelled in
/// the programme list, rewarded visible before the free weeks run out
/// (opens one more week for 7 days). Pro removes all.
///
/// Sensitive-category blocking (dating, gambling, alcohol, weight-loss
/// and similar) is an AdMob console control with no API; the exact
/// categories to block are documented in docs/ads.md and must be set
/// in the console for both app records. Nothing in code can set them.
class AdConfig {
  AdConfig._();

  /// Google's test publisher. Nothing in this app may point at it.
  static const String testPublisher = 'ca-app-pub-3940256099942544';

  // App records: created by the owner in the AdMob console
  // 2026-12-21 as 'pelvicfloortrainer' (Android + iOS, 5 units each,
  // read live run 50792662560). Store linking after publication and
  // sensitive-category blocking are console steps (docs/ads.md).
  static const String androidAppId = 'ca-app-pub-1953373847953177~7409970047';
  static const String iosAppId = 'ca-app-pub-1953373847953177~7244292399';

  static const String androidBannerUnitId = 'ca-app-pub-1953373847953177/3305047383';
  static const String iosBannerUnitId = 'ca-app-pub-1953373847953177/3662296721';
  static const String androidRewardedUnitId = 'ca-app-pub-1953373847953177/1445170807';
  static const String iosRewardedUnitId = 'ca-app-pub-1953373847953177/5961157005';
  static const String androidInterstitialUnitId = 'ca-app-pub-1953373847953177/8625336029';
  static const String iosInterstitialUnitId = 'ca-app-pub-1953373847953177/7274238670';
  static const String androidAppOpenUnitId = 'ca-app-pub-1953373847953177/8395748653';
  static const String iosAppOpenUnitId = 'ca-app-pub-1953373847953177/4648075337';
  static const String androidNativeUnitId = 'ca-app-pub-1953373847953177/3334993666';
  static const String iosNativeUnitId = 'ca-app-pub-1953373847953177/2349215055';

  /// Non-personalised ads only, always (owner rule 2026-12-20):
  /// no ATT prompt, no tracking declaration.
  static bool nonPersonalized = true;

  static bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;

  static String get appId => isIos ? iosAppId : androidAppId;

  static String get bannerUnitId =>
      isIos ? iosBannerUnitId : androidBannerUnitId;
  static String get rewardedUnitId =>
      isIos ? iosRewardedUnitId : androidRewardedUnitId;
  static String get interstitialUnitId =>
      isIos ? iosInterstitialUnitId : androidInterstitialUnitId;
  static String get appOpenUnitId =>
      isIos ? iosAppOpenUnitId : androidAppOpenUnitId;
  static String get nativeUnitId =>
      isIos ? iosNativeUnitId : androidNativeUnitId;

  /// Capture builds run with ads off: a store screenshot may not carry
  /// an ad. Defaults to false, so only the screenshot job turns it on.
  static const bool captureMode =
      !kReleaseMode && bool.fromEnvironment('CAPTURE_MODE');

  static bool get isConfigured =>
      !captureMode &&
      isReal(androidAppId) &&
      isReal(iosAppId) &&
      isReal(androidBannerUnitId) &&
      isReal(iosBannerUnitId) &&
      isReal(androidRewardedUnitId) &&
      isReal(iosRewardedUnitId) &&
      isReal(androidInterstitialUnitId) &&
      isReal(iosInterstitialUnitId) &&
      isReal(androidAppOpenUnitId) &&
      isReal(iosAppOpenUnitId) &&
      isReal(androidNativeUnitId) &&
      isReal(iosNativeUnitId);

  static final RegExp _shape = RegExp(r'^ca-app-pub-\d{16}[~/]\d+$');

  /// A real AdMob id: the publisher and unit shape, and not the test
  /// publisher.
  static bool isReal(String id) =>
      _shape.hasMatch(id) && !id.startsWith(testPublisher);
}
