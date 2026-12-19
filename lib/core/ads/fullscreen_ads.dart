import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_config.dart';
import 'ads_init.dart';

/// Interstitial and app-open placements, frequency-capped and pro-free.
///
/// Interstitial: only at a natural break after a completed session
/// (never inside a session, never in the symptom log), at most once
/// every 4 hours, never on launch or on a button tap.
/// App open: only on a warm resume after at least 15 seconds in the
/// background, never on cold start (so onboarding and the first screen are
/// never covered), 4-hour expiry, and a 30-second cooldown after any other
/// fullscreen ad. Pro users get neither.
class FullscreenAds {
  FullscreenAds._();

  static InterstitialAd? _interstitial;
  static AppOpenAd? _appOpen;
  static DateTime? _appOpenLoadedAt;
  static DateTime? _lastInterstitialShownAt;
  static bool _showing = false;

  static bool get _eligible =>
      !kIsWeb && AdConfig.isConfigured && AdsInit.adsReady.value && !AdsInit.pro;

  static AdRequest get _request =>
      AdRequest(nonPersonalizedAds: AdConfig.nonPersonalized);

  static void preload() {
    if (!_eligible) return;
    _loadInterstitial();
    _loadAppOpen();
  }

  static void _loadInterstitial() {
    if (_interstitial != null || !_eligible) return;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialUnitId,
      request: _request,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) { _interstitial = ad; debugPrint('${AdsInit.logTag}: interstitial loaded'); },
        onAdFailedToLoad: (error) => debugPrint(
            '${AdsInit.logTag}: interstitial load failed ${error.code}'),
      ),
    );
  }

  static void _loadAppOpen() {
    if (_appOpen != null || !_eligible) return;
    AppOpenAd.load(
      adUnitId: AdConfig.appOpenUnitId,
      request: _request,
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint('${AdsInit.logTag}: appOpen loaded');
          _appOpen = ad;
          _appOpenLoadedAt = DateTime.now();
        },
        onAdFailedToLoad: (error) => debugPrint(
            '${AdsInit.logTag}: appOpen load failed ${error.code}'),
      ),
    );
  }

  /// A natural break: the user just finished a session.
  static void maybeShowInterstitial() {
    if (!_eligible || _showing) return;
    final last = _lastInterstitialShownAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(hours: 4)) {
      return;
    }
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    _showing = true;
    _lastInterstitialShownAt = DateTime.now();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        AdsInit.lastFullscreenDismissedAt = DateTime.now();
        _showing = false;
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _showing = false;
        ad.dispose();
        _loadInterstitial();
      },
    );
    debugPrint('${AdsInit.logTag}: interstitial showing');
    ad.show();
  }

  /// Warm resume only; [backgroundFor] is how long the app was away.
  static void maybeShowAppOpen(Duration backgroundFor) {
    if (!_eligible || _showing) {
      debugPrint('${AdsInit.logTag}: appOpen skipped '
          'eligible=$_eligible showing=$_showing');
      return;
    }
    if (backgroundFor < const Duration(seconds: 15)) {
      debugPrint('${AdsInit.logTag}: appOpen skipped short background '
          '${backgroundFor.inSeconds}s');
      return;
    }
    final dismissed = AdsInit.lastFullscreenDismissedAt;
    if (dismissed != null &&
        DateTime.now().difference(dismissed) < const Duration(seconds: 30)) {
      debugPrint('${AdsInit.logTag}: appOpen cooldown after fullscreen ad');
      return;
    }
    final ad = _appOpen;
    final loadedAt = _appOpenLoadedAt;
    if (ad == null || loadedAt == null) {
      debugPrint('${AdsInit.logTag}: appOpen not loaded yet, loading');
      _loadAppOpen();
      return;
    }
    if (DateTime.now().difference(loadedAt) > const Duration(hours: 4)) {
      ad.dispose();
      _appOpen = null;
      _loadAppOpen();
      return;
    }
    _appOpen = null;
    _showing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        AdsInit.lastFullscreenDismissedAt = DateTime.now();
        _showing = false;
        ad.dispose();
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        _showing = false;
        ad.dispose();
        _loadAppOpen();
      },
    );
    debugPrint('${AdsInit.logTag}: appOpen showing');
    ad.show();
  }
}
