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

  // App records: the surplus manual records formerly named
  // nooraniqaida.learnquran (that app has no ads by owner rule),
  // read live 2026-12-19, 5 units per platform. AdMob create is
  // permission-denied via API/MCP and rename has no API, so the
  // console rename to pelvicfloortrainer + store linking after
  // publication + sensitive-category blocking are the owner's
  // console steps (docs/ads.md). The ids themselves are real.
  static const String androidAppId = 'ca-app-pub-1953373847953177~1063672675';
  static const String iosAppId = 'ca-app-pub-1953373847953177~1339004845';

  static const String androidBannerUnitId =
      'ca-app-pub-1953373847953177/5278249850';
  static const String iosBannerUnitId =
      'ca-app-pub-1953373847953177/2404674502';
  static const String androidRewardedUnitId =
      'ca-app-pub-1953373847953177/3965168182';
  static const String iosRewardedUnitId =
      'ca-app-pub-1953373847953177/6124427666';
  static const String androidInterstitialUnitId =
      'ca-app-pub-1953373847953177/8970082857';
  static const String iosInterstitialUnitId =
      'ca-app-pub-1953373847953177/9968624708';
  static const String androidAppOpenUnitId =
      'ca-app-pub-1953373847953177/2281706378';
  static const String iosAppOpenUnitId =
      'ca-app-pub-1953373847953177/1909850489';
  static const String androidNativeUnitId =
      'ca-app-pub-1953373847953177/2652086510';
  static const String iosNativeUnitId =
      'ca-app-pub-1953373847953177/4811345995';

  /// Set by the ATT answer on iOS: authorised means personalised ads may
  /// be requested; anything else is non-personalised only.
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
      bool.fromEnvironment('CAPTURE_MODE') && !kReleaseMode;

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
