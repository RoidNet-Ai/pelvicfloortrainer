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

  // App records: filled from the live AdMob account when provisioned.
  static const String androidAppId = '';
  static const String iosAppId = '';

  static const String androidBannerUnitId = '';
  static const String iosBannerUnitId = '';
  static const String androidRewardedUnitId = '';
  static const String iosRewardedUnitId = '';
  static const String androidInterstitialUnitId = '';
  static const String iosInterstitialUnitId = '';
  static const String androidAppOpenUnitId = '';
  static const String iosAppOpenUnitId = '';
  static const String androidNativeUnitId = '';
  static const String iosNativeUnitId = '';

  /// Set by the ATT answer on iOS: authorised means personalised ads may
  /// be requested; anything else is non-personalised only.
  static bool nonPersonalized = false;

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
  static const bool captureMode = bool.fromEnvironment('CAPTURE_MODE');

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
