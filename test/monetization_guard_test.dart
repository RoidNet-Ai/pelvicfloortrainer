// Monetization guards (owner decision 2026-12-19): generous permanent
// free tier, fail-closed paid weeks, health-safe ad placements,
// rating only at a value moment, contact by market, manual iOS
// signing, no template residue.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pelvicfloortrainer/core/ads/ad_config.dart';
import 'package:pelvicfloortrainer/core/billing/billing.dart';
import 'package:pelvicfloortrainer/core/config/app_config.dart';
import 'package:pelvicfloortrainer/core/review_prompt.dart';
import 'package:pelvicfloortrainer/core/state/entitlements.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  test('free tier: weeks 1-2 open, 3-12 locked, report locked', () {
    expect(weekUnlocked(Tier.free, 1), isTrue);
    expect(weekUnlocked(Tier.free, 2), isTrue);
    for (var w = 3; w <= 12; w++) {
      expect(weekUnlocked(Tier.free, w), isFalse, reason: 'week $w');
      expect(weekUnlocked(Tier.subscriber, w), isTrue);
      expect(weekUnlocked(Tier.lifetime, w), isTrue);
    }
    expect(reportUnlocked(Tier.free), isFalse);
    expect(reportUnlocked(Tier.subscriber), isTrue);
  });

  test('rewarded opens exactly one week for 7 days', () {
    final now = DateTime(2026, 12, 19);
    final rewarded = RewardedWeek(3, now.add(const Duration(days: 7)));
    expect(weekUnlocked(Tier.free, 3, rewarded: rewarded, now: now), isTrue);
    expect(weekUnlocked(Tier.free, 4, rewarded: rewarded, now: now), isFalse);
    expect(
        weekUnlocked(Tier.free, 3,
            rewarded: rewarded, now: now.add(const Duration(days: 8))),
        isFalse);
    expect(nextRewardedWeek(Tier.free, null, now), 3);
    expect(nextRewardedWeek(Tier.free, rewarded, now), 4);
    expect(nextRewardedWeek(Tier.subscriber, null, now), isNull);
  });

  test('six products, discount pair, no add-ons', () {
    expect(BillingConfig.defaultProducts,
        ['pro_yearly', 'pro_monthly', 'pro_weekly', 'pro_lifetime']);
    expect(BillingConfig.discountProducts,
        ['pro_yearly_discount', 'pro_lifetime_discount']);
    expect(BillingConfig.entitlement, 'pro');
  });

  test('ad ids are real or empty, never the test publisher', () {
    for (final id in [
      AdConfig.androidAppId, AdConfig.iosAppId,
      AdConfig.androidBannerUnitId, AdConfig.iosBannerUnitId,
      AdConfig.androidRewardedUnitId, AdConfig.iosRewardedUnitId,
      AdConfig.androidInterstitialUnitId, AdConfig.iosInterstitialUnitId,
      AdConfig.androidAppOpenUnitId, AdConfig.iosAppOpenUnitId,
      AdConfig.androidNativeUnitId, AdConfig.iosNativeUnitId,
    ]) {
      expect(id.startsWith(AdConfig.testPublisher), isFalse);
      expect(id.isEmpty || AdConfig.isReal(id), isTrue, reason: id);
    }
  });

  test('no ad placement inside session or symptom log', () {
    final session = read('lib/features/session/session_page.dart');
    final log = read('lib/features/log/log_page.dart');
    for (final src in [session, log]) {
      expect(src.contains('BannerAdBar'), isFalse);
      expect(src.contains('NativeAdCard'), isFalse);
      expect(src.contains('RewardedUnlockCard'), isFalse);
    }
    // Interstitial only from the completed-session Done tap.
    expect(session.contains('maybeShowInterstitial'), isTrue);
    final app = read('lib/app.dart');
    expect(app.contains("'/session'"), isTrue);
    expect(app.contains("'/log'"), isTrue);
    expect(app.contains('shell.currentIndex != 2'), isTrue,
        reason: 'banner hidden on the log tab');
    expect(app.contains('height: 60'), isTrue, reason: 'slim bottom bar');
  });

  test('paywall: store prices, discount on close, restore, terms', () {
    final paywall = read('lib/features/paywall/paywall_page.dart');
    expect(paywall.contains('priceString'), isTrue);
    expect(paywall.contains('_discountShown = true'), isTrue);
    expect(paywall.contains('payRestore'), isTrue);
    expect(paywall.contains('termsOfUseUrl'), isTrue);
    expect(paywall.contains('privacyPolicyUrl'), isTrue);
    expect(paywall.contains('onTap: null'), isFalse,
        reason: 'no dead paywall options');
    // No hardcoded USD prices in the paywall UI.
    expect(RegExp(r'\$\d').hasMatch(paywall), isFalse);
  });

  test('rating only at a value moment, capped', () {
    final now = DateTime(2026, 12, 19);
    expect(
        ReviewPrompt.eligible(askCount: 0, lastAsk: null, now: now,
            finishedSessions: 2),
        isFalse);
    expect(
        ReviewPrompt.eligible(askCount: 0, lastAsk: null, now: now,
            finishedSessions: 3),
        isTrue);
    expect(
        ReviewPrompt.eligible(askCount: 3, lastAsk: null, now: now,
            finishedSessions: 99),
        isFalse);
    expect(
        ReviewPrompt.eligible(
            askCount: 1,
            lastAsk: now.subtract(const Duration(days: 10)),
            now: now,
            finishedSessions: 99),
        isFalse);
  });

  test('contact by market', () {
    expect(AppConfig.getWhatsappUrl('ar'),
        contains(Uri.encodeComponent('خدمات تطوير التطبيقات')));
    expect(AppConfig.getWhatsappUrl('en'),
        isNot(contains('development')));
    expect(AppConfig.supportEmailUrl, startsWith('mailto:info@roidnet.com'));
  });

  test('iOS manual signing, PrivacyInfo, no ATT, no template residue', () {
    final pbx = read('ios/Runner.xcodeproj/project.pbxproj');
    expect(pbx.contains('CODE_SIGN_STYLE = Automatic'), isFalse);
    expect(pbx.contains('PrivacyInfo.xcprivacy in Resources'), isTrue);
    expect(File('ios/Runner/PrivacyInfo.xcprivacy').existsSync(), isTrue);
    final plist = read('ios/Runner/Info.plist');
    expect(plist.contains('NSUserTrackingUsageDescription'), isFalse);
    final privacy = read('ios/Runner/PrivacyInfo.xcprivacy');
    expect(privacy.contains('<key>NSPrivacyTracking</key>\n\t<false/>'), isTrue);
    expect('NSPrivacyCollectedDataTypeLinked'.allMatches(privacy).length, 9);
    expect(privacy.contains('doubleclick'), isFalse);
    expect(plist.contains('GADApplicationIdentifier'), isTrue);
    expect(File('assets/plan/plans.json').existsSync(), isFalse);
    final lib = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.readAsStringSync())
        .join('\n');
    expect(lib.toLowerCase().contains('walkingplan'), isFalse);
    expect(lib.contains('app_tracking_transparency'), isFalse);
    expect(lib.contains('requestTrackingAuthorization'), isFalse);
    expect(lib.contains('3940256099942544'), isTrue,
        reason: 'test publisher constant only as a guard');
  });

  test('native ad factory uses MediaView both platforms', () {
    final kt = read(
        'android/app/src/main/kotlin/com/roidnet/pelvicfloortrainer/ListTileNativeAdFactory.kt');
    expect(kt.contains('MediaView'), isTrue);
    expect(kt.contains('adView.mediaView = mediaView'), isTrue);
    final swift = read('ios/Runner/AppDelegate.swift');
    expect(swift.contains('MediaView()'), isTrue);
    expect(swift.contains('mediaContent'), isTrue);
  });
}
