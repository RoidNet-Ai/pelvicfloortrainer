# Store answers — pelvicfloortrainer 1.1.0+2 (2026-12-19)

Copy-ready answers for the no-API console forms. They match the
shipped code: RevenueCat purchases, Google AdMob in the free tier,
ATT then UMP on iOS, no account, no analytics/crash SDK, no backend,
health entries (sessions, symptom log, reminders, report data) stay
on the device. Dashboard mirror: roidnet-dashboard
`apps/data/pelvicfloortrainer.json` + `apps/data-safety/pelvicfloortrainer.csv`
(same content as `docs/store/data-safety.csv` here).

## Identity

- English store name: Pelvic Floor Trainer: Kegel
- Arabic store name: تمارين كيجل: قاع الحوض
- Turkish store name: Pelvik Taban Egzersizleri
- Package / bundle: com.roidnet.pelvicfloortrainer
- Package without com.roidnet: pelvicfloortrainer
- Privacy Policy: https://roidnet.com/links/app-privacy.html
- Terms of Use: https://roidnet.com/links/app-terms.html
- Support email: info@roidnet.com
- Copyright: 2026 RoidNet

## Google Play

- App type + category: App — Health & Fitness
- Tags (verbatim from the official Google Play tags list in
  RoidNet-Ai/skills, ordered by relevance):
  Health & fitness, Workout, Self-help, Activity tracker, Medical,
  Lifestyle
- Contains ads: Yes
- In-app purchases: Yes
- Target audience: 18+
- Content rating: answer the questionnaire truthfully — no violence,
  gambling, user-generated content, social features or unrestricted
  web; health/wellness exercise content with a symptom log; ads and
  purchases present. Expected outcome is the lowest rating the
  questionnaire assigns for that combination; do not pre-claim a
  rating the console has not computed.
- App access: Some functionality is restricted. Weeks 1-2, a daily
  beginner session, reminders, the symptom log and basic progress
  are free without an account. Weeks 3-12 and the 12-week report
  need Pro (subscription/lifetime) or a rewarded video that opens
  one week for 7 days. No login exists, so no demo credentials.
- Notifications: Yes — local session reminders scheduled on the
  phone; no push service.
- Financial features: No — my app doesn't provide any financial
  features.
- Health declaration: Yes, health app — guided pelvic floor muscle
  training programme with a symptom log. It follows the dose stated
  in NICE NG123, records only what the person enters on the device,
  and does not diagnose, treat, cure, prevent or monitor any
  condition and is not a medical device. No Health Connect, no
  health-data sharing, no clinician messaging.
- Data Safety: import `data-safety.csv`. In words: Purchase history
  collected for app functionality (RevenueCat, encrypted in
  transit); App interactions and Device or other IDs collected and
  shared with Google for advertising (AdMob); no account creation;
  sessions/symptom log/reminders are not collected or shared.

## Apple App Store

- Primary category: Health & Fitness. Secondary: Lifestyle.
- Age rating answers: Advertising Yes; Health or wellness topics
  Yes; Medical or treatment information Infrequent or Mild; every
  other item None/No. Apple computes 13+.
- Export compliance / encryption: No non-exempt encryption;
  standard HTTPS only (store, RevenueCat, AdMob).
  `ITSAppUsesNonExemptEncryption=false` is set in Info.plist.
- Content rights: does not use third-party content.
- Release type: MANUAL. Availability: all 175 territories.
- App Privacy (publish in App Store Connect; matches
  PrivacyInfo.xcprivacy, NSPrivacyTracking=true):
  1. Device ID — Third-Party Advertising — Linked No — Tracking Yes
  2. Advertising Data — Third-Party Advertising — Linked No — Tracking Yes
  3. Product Interaction — Third-Party Advertising — Linked No — Tracking Yes
  4. Purchase — App Functionality — Linked No — Tracking No
  Data linked to you: None (no account, no login, no identifier that
  names the user). Refusing ATT keeps the app working with
  non-personalised ads.
- Review notes: `docs/store/app-review-notes.txt`.

## Products (both stores + RevenueCat entitlement pro)

pro_weekly USD 2.99/week; pro_monthly USD 6.99/month;
pro_yearly USD 29.99/year with 7-day free trial;
pro_yearly_discount USD 19.99/year (discount page only);
pro_lifetime USD 59.99 once;
pro_lifetime_discount USD 39.99 once (discount page only).
Every plan unlocks weeks 3-12 and the report and removes all ads.

## Owner console steps that no API can do (evidence in repo history)

1. Create the App Store Connect app record for bundle
   com.roidnet.pelvicfloortrainer (ASC API refuses CREATE on apps,
   403; bundle id Z79R3FHX57 already registered). Suggested SKU:
   pelvicfloortrainer, primary locale en-US.
2. Create the Google Play app for com.roidnet.pelvicfloortrainer
   (Play API has no create-app; edits return 404 until it exists).
3. AdMob console: rename the two surplus nooraniqaida.learnquran
   records (real ids already wired in code) to pelvicfloortrainer,
   link them to the stores after publication, block sensitive
   categories (see docs/ads.md), create UMP forms if asked.
4. Publish App Privacy and the Play declarations above from these
   prepared answers; manual Apple release after approval.
