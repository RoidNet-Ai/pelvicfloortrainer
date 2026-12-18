# Engineering decisions

| Date | Product or engineering decision | Effect |
|---|---|---|
| 2026-12-18 | The programme has twelve weeks with daily guided sessions, progression, rest days, and adherence tracking. The symptom log and safety guidance are part of the core app. | Programme, reminders, logging and the 12-week report. |
| 2026-12-18 | Show NICE NG123 1.4.5 and 1.4.4 with a source link. Show country sources with dates and links; label external guidance where no local recommendation was found. | First-screen dose and country-aware sources. |
| 2026-12-18 | Support English, Arabic and Turkish. Arabic uses RTL layout, Latin digits and Almarai. | UI, reports and captions use consistent text and layout. |
| 2026-12-18 | Ship imagery and cues with the app. Use motion for guided cues and progress; honor reduced motion and stop animation when backgrounded. | Offline assets and accessible motion. |
| 2026-12-18 | Test builds keep all weeks and the report open, without ads or purchases. Do not enable a paywall until purchases and restore are verified. | Preview builds can be tested without a store transaction. |
| 2026-12-18 | Keep the repo, build execution and APK delivery private. Do not generate or change production signing material. Do not upload to stores from the test workflow. | Private test builds only. |
| 2026-12-18 | No advertising SDK in a shipped build before the privacy policy covers the actual app data and ad behavior. | Advertising stays off pending policy and consent review. |

This log records product and engineering facts. Keep private correspondence and authorization records out of the repository, commit messages, workflow logs and build artifacts.
