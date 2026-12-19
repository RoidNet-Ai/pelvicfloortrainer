# Engineering decisions

| Date | Product or engineering decision | Effect |
|---|---|---|
| 2026-12-18 | The programme has twelve weeks with daily guided sessions, progression, rest days, and adherence tracking. The symptom log and safety guidance are part of the core app. | Programme, reminders, logging and the 12-week report. |
| 2026-12-18 | Show NICE NG123 1.4.5 and 1.4.4 with a source link. Show country sources with dates and links; label external guidance where no local recommendation was found. | First-screen dose and country-aware sources. |
| 2026-12-18 | Support English, Arabic and Turkish. Arabic uses RTL layout, Latin digits and Almarai. | UI, reports and captions use consistent text and layout. |
| 2026-12-18 | Ship imagery and cues with the app. Use motion for guided cues and progress; honor reduced motion and stop animation when backgrounded. | Offline assets and accessible motion. |
| 2026-12-19 | Monetization decision delegated by the owner: generous permanent free tier (weeks 1-2, daily beginner session, reminders, symptom log, basic progress); Pro subscription/lifetime unlocks weeks 3-12 and the report and removes ads; rewarded video opens one week for 7 days. Prices USD weekly 2.99, monthly 6.99, yearly 29.99 with 7-day trial, yearly discount 19.99, lifetime 59.99, lifetime discount 39.99. | RevenueCat fail-closed, real store prices, discount on paywall close, restore/Terms/Privacy. See docs/market-study-2026-12-19.md. |
| 2026-12-19 | API/CI only. The repo is made public only for builds (private minutes exhausted) after a secret scan, then returned private immediately after build/upload. iOS signing is manual and pinned to the existing distribution certificate; never create/revoke certificates in CI. | Store records that no API can create, AdMob console rename/blocking/UMP, and no-API store forms are owner console steps with prepared answers. |
| 2026-12-19 | All five ad formats in the free tier at health-safe placements only: never inside a session or the symptom log; banner above a compact bottom bar and collapsing when unfilled; interstitial after a completed session; app-open on warm resume only; native labelled in the programme list; rewarded visible before free exhaustion. Pro removes all. ATT before UMP on iOS. | PrivacyInfo, App Privacy and Data Safety answers match the shipped AdMob + RevenueCat code; health entries stay on device. |

This log records product and engineering facts. Keep private correspondence and authorization records out of the repository, commit messages, workflow logs and build artifacts.
