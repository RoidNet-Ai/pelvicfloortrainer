# Build values: one page to paste from

Every id this app needs at build time. Nothing here is written into the source;
an empty value means that feature is off in that build. CI passes them, and the
app reads them with `--dart-define` (or the workflow's env).

| Value | What it is | Empty means |
|---|---|---|
| `ADMOB_APP_ID_ANDROID` | AdMob app id, `ca-app-pub-…~…` | no ads, no SDK initialised |
| `ADMOB_REPORT_BANNER` | banner unit for the 12-week report | no banner there |
| `ADMOB_LOG_BANNER` | banner unit for the symptom log | no banner there |
| `PELVIC_SUB_MONTHLY` | subscription product id, monthly | that option is hidden |
| `PELVIC_SUB_YEARLY` | subscription product id, yearly (the default tier) | that option is hidden |
| `PELVIC_LIFETIME` | one-time product id, lifetime | that option is hidden |

## What is set in the store, not here

Prices live in Play Console, never in code. The paywall asks the store for the
product and shows the store's own localized price, so the app cannot disagree
with the listing. The numbers agreed for this app:

- monthly: $3.99
- yearly: $19.99, shown as the default tier, "about $1.67 a month"
- lifetime: $49.99, one payment
- no trial on top of the two free weeks

## The rules that ride with these values

- No ad on the session screen, ever, on any plan.
- Free tier keeps weeks 1 and 2, the symptom log and the red-flag screen forever.
- The consent flow runs before the first ad request and needs a privacy policy
  that actually covers health data, which this fleet still does not have.
