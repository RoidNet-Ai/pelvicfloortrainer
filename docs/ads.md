# Ads: health-safe placements (owner decision 2026-12-19)

Supersedes the 2026-12-18 "no ads" note. The free tier carries all
five AdMob formats; Pro removes every one.

## Placements (never inside a session, never in the symptom log)

- Banner: above the compact (60dp) bottom bar on the shell tabs
  except the log tab; collapses to nothing when unfilled, loading,
  or Pro. The session and report screens are outside the shell and
  carry no banner.
- Interstitial: only after a completed session, at the Done tap,
  at most once every 4 hours. Never on launch, never mid-session.
- App open: warm resume only (15+ seconds in background), never on
  cold start, never over session/log/paywall/report/disclaimer,
  30-second cooldown after any fullscreen ad.
- Native: labelled "Ad" in the programme week list after week 2,
  rendered by the app's own factory with a real MediaView
  (Android `ListTileNativeAdFactory`, iOS `ListTileNativeAdFactory`).
- Rewarded: card on Today and Programme, visible before the free
  weeks run out; one video opens the next locked week for 7 days.

## Consent and tracking

Non-personalised ads only (owner rule 2026-12-20): no ATT prompt,
no NSUserTrackingUsageDescription, PrivacyInfo exactly 9 types
Not Linked / Tracking No, NSPrivacyTracking=false, empty tracking
domains. UMP consent where required, awaited, before any request.
Pro users never start the ads path.

## Sensitive categories (console-only, no API)

AdMob category blocking has no API. For both app records, in the
AdMob console (Blocking controls), block at minimum: dating,
gambling and betting, alcohol, tobacco, weight-loss and body-image
products, cosmetic procedures, sexual and reproductive health
products, and get-rich-quick / payday lending. Until that console
step is done, this list is the prepared answer, not a claim.

## Identifiers

Real app/unit ids live in `lib/core/ads/ad_config.dart` (committed,
never the test publisher), the Android manifest placeholder from
`android/gradle.properties`, and `ios/Flutter/AdMob.xcconfig`.
`AdConfig.isConfigured` is false until every id is real, so a build
without records runs ad-free instead of serving test ads.
