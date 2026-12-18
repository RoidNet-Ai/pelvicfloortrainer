# Ads: prepared, not present

The app ships with no ad SDK and no tracking. That is the owner's instruction for
this app (18 Dec 2026, 16:50) and it is what the store copy says: "No account. No
ads. No cloud. Everything stays on your phone."

This file records what would have to be true for that to change, so the decision
is one word rather than a rebuild.

## What exists now

`lib/core/config/ad_config.dart` reads four values at build time and nothing else:

| dart-define | What it is |
|---|---|
| `ADMOB_APP_ID_ANDROID` | the AdMob application id |
| `ADMOB_REPORT_BANNER` | banner unit for the 12-week report screen |
| `ADMOB_LOG_BANNER` | banner unit for the symptom log screen |

`AdsConfig.enabled` is true only when the app id and at least one unit id are
supplied. A build with no values is an ad-free build, which is what is built
today. No id is ever written into the repo, and CI passes them from its own
secrets.

## What has to happen before an ad can be requested

1. The SDK (`google_mobile_ads`) added to `pubspec.yaml`, plus the AdMob app id
   in the Android manifest, both from the build values.
2. Google's UMP consent flow, initialised before the first request, with a
   "manage options" route that stays reachable from settings.
3. A privacy policy URL that actually covers health data, in the app and in the
   listing. This is the blocker: `https://roidnet.com/links/app-privacy.html`
   resolves, but it is a general app policy and nobody has approved it for a
   health app. An ad SDK shipping before that is a policy risk, not a product.
4. Ads only on the report and the log. Never in a session, never on the first
   screen, never between a contraction and its release.

## The other half of the money question

The programme stays free. The paid thing, if there is one, is the Clinician
Pack: the 12-week report as a clean printable PDF, the symptom chart over time,
and extra programme variants (postnatal progression, post-surgery ramp). One
payment, no subscription, no account, nothing removed from the free app.

## The purchase, prepared the same way

`lib/core/config/purchase_config.dart` reads one product id at build time:
`PELVIC_CLINICIAN_PACK_ID`. Empty means nothing is for sale, which is what ships
today. The billing SDK is not in the app yet, for the same reason the ad SDK is
not: the listing and the first screen promise a free programme with no ads, and
that copy has to be settled before anything is sold or shown.

What the pack contains, and what it must never contain: it may add the printable
report, the symptom chart over time and the extra programme variants. It may not
remove a session, a path, a cue or a source from the free app.
