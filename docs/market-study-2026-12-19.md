# Market study and monetization decision — 2026-12-19

Decision delegated by the owner on 2026-12-19 and implemented in full.
This document records the evidence, the decision, and how this app
answers each repeated competitor complaint. No health claim is made
here or in the listing: the app is guided exercise and information,
not a medical device, and it does not diagnose, treat, cure or
prevent any condition.

## What competitors charge (checked 2026-12-19)

| App | Model | Price (USD) |
|---|---|---|
| Squeezy | Paid download, no subscription | 4.99 once |
| Kegel Trainer (Olson) | Free with ads, optional Pro | 2.99/month, 19.99/year; 3.99 removes ads |
| Easy Kegel | Free, one-time Pro | 2.99 once |
| Kegelia | Free 1-minute beginner session forever, subscription for the rest | 9.99/month, 39.99/year |
| Dr. Kegel | Subscription only, everything locked | from 4.99/week, 29.99-59.99/year |
| Stamena | Subscription (was one-time; see complaints) | 19.99/month, 59.99/year |
| Every Mother | Subscription programme | 24.99/month, 119.99/year |
| Expecting and Empowered | Subscription programme | 19.99/month, 149.99/year |
| Perifit / Elvie / Emy | Insertable sensor + app | device about 149-199, premium extra |

Sources:
- https://www.healthclass.app/resources/compare/pelvic-floor-app-prices
  (listings read 2026-12-07, updated 2026-12-18)
- https://altaitools.com/top/best-kegel-apps/ (updated 2026-12-17)
- https://kegelia.app/compare-kegel-exercise-apps (facts checked
  2026-09-22 to 2026-12-02)
- https://kegelia.app/best-kegel-app-for-men (checked 2026-11-24)
- https://apppricer.com/app/1500150999 (prices current 2026-12-16)

Reading: the market splits into cheap one-time timers (about 3-5 USD,
thin content), subscription programmes (about 30-60 USD/year for a
timer-plus-plan, 100+ USD/year for coached postpartum programmes),
and three-figure hardware. A 12-week, four-path programme with a
symptom log and a clinician-readable report is more than a timer and
less than a coached programme, so it prices in the middle, below the
subscription-only rivals, with a permanent generous free tier that
the locked-everything rivals do not offer.

## What users repeatedly complain about, and our answer

Evidence: 1,047 negative (1-3 star) reviews of the 17 most used
Kegel apps since January 2024, grouped by cause
(https://medium.com/@xarlondeveloper/we-read-1-047-bad-reviews-of-kegel-apps-almost-none-were-about-the-exercises-fb18b842d1f6),
plus the Stamena relaunch reviews
(https://apps.apple.com/us/app/1106687104?see-all=reviews&platform=iphone
and https://www.adaging.io/blog/stamena-app-review, checked
2026-12-14) and Kegel Trainer Exercises reviews
(https://apppricer.com/app/1500150999).

1. **Charges and traps (352 reviews; "I can't cancel" 94 times).**
   Our answer: prices come from the store and are shown before any
   tap; the yearly plan states its 7 free days and the auto-renew
   terms on the paywall itself; cancel is in the store account, said
   plainly; restore is on the paywall; no separate add-on purchases
   exist to be surprised by.
2. **Paywall after a long questionnaire (133).** Our answer: no
   questionnaire before value. Onboarding is path and reminder times
   only, the dose and the free/paid split are stated on the first
   screens, and weeks 1-2 are open before any paywall is reachable.
3. **Everything locked after a day or two ("hidden paywall after
   just two days", "doesn't let you have free basic package").**
   Our answer: a permanent free tier — weeks 1-2, a daily beginner
   session forever, reminders, the symptom log, basic progress. A
   rewarded video opens one more week for 7 days, visible before the
   free weeks run out.
4. **A lifetime purchase turned into a subscription (63; the Stamena
   relaunch).** Our answer: the lifetime product is a real
   non-consumable that unlocks the same Pro forever, sold alongside
   subscriptions from day one; what is free today stays free.
5. **Reminders that never arrive (77) and progress that disappears
   (72).** Our answer: local reminders at the user's chosen times,
   scheduled on-device; sessions and log are stored on the phone and
   a missed day never resets the programme.
6. **"Too expensive for a timer" / thin content for the price.**
   Our answer: the paid content is the full progression (weeks 3-12,
   holds growing 3 to 10 seconds, four paths), the 12-week PDF
   report, and no ads — priced below Dr. Kegel/Stamena yearly and
   far below coached programmes, with the dose and its source stated
   in the open (NICE NG123 1.4.4/1.4.5,
   https://www.nice.org.uk/guidance/ng123).

## The decision (USD, store-equalized elsewhere)

- Free forever: weeks 1-2, daily beginner session, reminders,
  symptom log, stop-if-it-hurts screen, basic progress.
- `pro_weekly` 2.99/week; `pro_monthly` 6.99/month;
  `pro_yearly` 29.99/year with a 7-day free trial;
  `pro_yearly_discount` 19.99/year (shown when the first paywall is
  closed); `pro_lifetime` 59.99 once;
  `pro_lifetime_discount` 39.99 once (discount offer).
- No separate paid add-ons. One entitlement (`pro`) for everything.
- Ads (free tier only, health-safe placements): banner above the
  compact bottom bar outside session/log and collapsing when
  unfilled; interstitial only after a completed session, capped;
  app-open only on warm resume, never first open, never over
  session/log/paywall; native labelled in the programme list;
  rewarded visible before free exhaustion, opens one week for
  7 days. Pro removes all. Never an ad inside a session or in the
  symptom log. Sensitive ad categories are blocked in the AdMob
  console (no API; list in docs/ads.md).

Before this decision the app was fully free with a dead paywall (no
purchase SDK, no ads, no store records). After it: the prices above,
implemented in code, both stores and RevenueCat.
