# Build values and monetization decision (2026-12-19)

Version: `1.1.0+2`. Package/bundle: `com.roidnet.pelvicfloortrainer`.

## Free and Pro

Free forever: weeks 1 and 2, a daily beginner session after that,
reminders, the symptom log, the stop-if-it-hurts screen and basic
progress. Pro unlocks weeks 3-12 and the 12-week report and removes
all ads. A rewarded video opens one more week for 7 days. If
RevenueCat or the store is unreachable, paid weeks stay locked and
the free tier stays open (fail-closed).

## Products (USD base prices; the paywall shows store prices only)

| Product | Price |
|---|---|
| `pro_weekly` | 2.99/week |
| `pro_monthly` | 6.99/month |
| `pro_yearly` | 29.99/year, 7-day free trial |
| `pro_yearly_discount` | 19.99/year, shown when the first paywall closes |
| `pro_lifetime` | 59.99 once |
| `pro_lifetime_discount` | 39.99 once, shown when the first paywall closes |

Entitlement: `pro`. Offerings: `default` and `discount`.
RevenueCat project: `proj006ad327`. Public SDK keys are built into
`lib/core/billing/billing.dart` and can be overridden by
`--dart-define=RC_ANDROID_KEY` / `RC_IOS_KEY`; an empty define falls
back to the built-in public key.

## Ads (free tier only, health-safe placements)

Real AdMob app/unit ids are committed in
`lib/core/ads/ad_config.dart`, `android/gradle.properties` and
`ios/Flutter/AdMob.xcconfig`. They are the records the owner created in the AdMob console
2026-12-21 named pelvicfloortrainer (Android ~7409970047, iOS
~7244292399, 5 units each, live run 50792662560); no id is invented
and no test id ships. Store linking after publication.

- Banner above the compact bottom bar, outside sessions and never on
  the symptom-log tab; collapses when unfilled.
- Interstitial only after a completed session, capped.
- App-open only on warm resume, never cold launch, never over a
  session/log/paywall/disclaimer/report.
- Native labelled `Ad` in the programme list after week 2.
- Rewarded entry visible on Today and Programme before the free
  weeks run out; opens one week for 7 days.
- Pro removes all ads. Non-personalised ads only, no ATT prompt
  (owner rule 2026-12-20).
- Sensitive ad categories are blocked in the AdMob console (no API);
  see `docs/ads.md`.

Market study and decision record: `docs/market-study-2026-12-19.md`.
Store answers: `docs/store/store-answers.md`.
