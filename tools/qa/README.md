# QA: CI + emulator proof

Two workflows, one shared build script. Everything builds on GitHub Actions
only; nothing here needs a local Flutter/Android setup.

| File | What it does |
|---|---|
| `.github/workflows/ci.yml` | push/PR/dispatch: `flutter analyze`, `flutter test` (see capture note), then the signed arm64 release APK as artifact `pelvicfloortrainer-<version>-arm64-release` |
| `.github/workflows/emulator_proof.yml` | dispatch only: builds the signed release APK and drives the first-run flow on an emulator; evidence artifact `pelvicfloortrainer-<version>-emulator-proof` |
| `tools/qa/build_release_apk.sh` | fail-closed signed release build + APK verification (package, version, ABIs, non-debug signer, icon resource) |
| `tools/qa/emulator_proof.sh` | the adb/uiautomator proof run itself |
| `tools/qa/TELEGRAM.md` | exact Telegram send/cleanup/verify route |

## Signing (fail-closed)

Same org secrets as `android_release.yml`: `KEYSTORE_BASE64`,
`KEYSTORE_STORE_PASSWORD`, `KEYSTORE_KEY_ALIAS`, and
`KEYSTORE_KEY_PASSWORD` (optional; PKCS12 falls back to the store
password). `RC_ANDROID_KEY` and `ADMOB_APP_ID_ANDROID` are passed through
when set; when unset, the built-in RevenueCat public key and the committed
`android/gradle.properties` AdMob app id are used (an empty
`ORG_GRADLE_PROJECT_ADMOB_APP_ID_ANDROID` would blank the committed id, so
the script only exports it when non-empty).

`android/app/build.gradle.kts` falls back to **debug signing** when
`android/key.properties` is absent. The build script therefore refuses to
build without the keystore secrets and, after building, verifies with
`apksigner` that the signer is not the Android Debug certificate. Secret
values are never printed; a missing secret is reported by name only.
Fork PRs get no secrets, so CI's build job fails there by design (the
analyze/test job still reports).

## Why capture_screens_test is excluded from CI tests

`test/capture_screens_test.dart` is the store-art capture job: it renders
screens and **writes PNGs** into `fastlane/screenshots/<locale>/raw/`
(`SHOT_DIR`/`SHOT_THEME`). It is not a unit test, so CI runs every other
`test/*_test.dart` explicitly (new test files are picked up automatically)
and the capture test stays a deliberate, separate run.

## Emulator proof: what is proved, and how to read it

The proof APK is the same signed release build (same version, signing and
dart-defines) carrying **arm64-v8a + x86_64**, because an arm64-only APK
cannot install on the x86_64 emulator image. CI's artifact is arm64-only.

Flow, by uiautomator text matching:
clean install -> launcher label/icon screenshot -> onboarding (5 steps:
welcome, dose, free/paid, path, reminder times) -> disclaimer -> home
(banner position vs bottom bar, rewarded entry) -> programme (weeks 1-2
free, native ad with `Ad` label after week 2, week 3 locked -> paywall
-> close -> discount offer -> close) -> a real week-1 session (no ad
inside; interstitial at the completed-session break) -> symptom log
(no banner) -> settings English (email support first) -> Arabic ->
Turkish -> English -> HOME 20s -> warm resume (app-open; a
loaded-but-unshown ad gets a second attempt after 60s in the
background) -> relaunches -> final pid/FATAL/ANR checks.

Bottom tabs (Today/Week/Symptom log/Settings) are tapped by the
bottom-most label match inside the bottom-bar strip — never a first match
in page content (home carries a `The program` action and a `Tonight`
kicker; tab semantics may also merge the label, e.g. `Program, tab 3 of
4`). Opening a tab retries label -> bar coordinates (mirrored in RTL) ->
label, dismissing any fullscreen ad before each tap and verifying the
destination by markers the previous screen does not carry after each
attempt; a tap alone never counts as success. The summary detail names
every attempt's route (`label-exact` / `label-contains` / `coords` /
`coords-rtl`). List searches scroll in small/tiny steps with end-of-list
detection (the visible-text signature stops changing) and a
from-the-top retry, so a row jumped over by one swipe — or a header
count inside merged semantics — is not reported missing; a genuinely
missing week row is
reported with the scroll evidence. Launch is proved by the
rendered onboarding plus no FATAL; pid/focus are retried (pidof can read
empty for a moment after launch) and reported as evidence, not as a
single-shot gate.

Verdicts in `proof-output/summary.txt` (also the run's step summary):

- **PASS** — proved on screen or in logcat.
- **NOTE** — not shown, but the reason is documented from evidence: an ad
  format no-filled (logcat `AdsInit: banner/native/interstitial/appOpen
  <code> ...`, placement collapsed with no placeholder), a native request
  proved in logcat (`AdsInit: native requesting ...`) with no fill/result
  inside the wait, or the paywall showed the explicit in-app
  store-unreachable state instead of a price (normal on an emulator with
  no Play account/products).
- **FAIL** — not proved and no documented reason, a silent ads path (no
  `AdsInit` log line at all), a loaded ad that never rendered/shown
  (app-open included, after its second longer-background attempt; a
  NOTE there needs an explicit cooldown/suppression log line), or any
  FATAL/ANR. For a missing native ad the script first revisits the
  placement around stage 2 (wait there, oscillate up/down) when logcat
  is silent or the ad loaded without rendering, then searches logcat
  more widely (all `AdsInit` lines, GMA SDK `Ads`/`MobileAds`
  failed-to-load/no-fill and general ad load/request lines, saved
  redacted to `logs/native-ad-search.txt`); an unattributed SDK line
  still FAILs, because banner/interstitial/app-open log the same lines
  and it does not prove the native placement ever requested. App-open
  evidence lines are saved to `logs/appopen-search.txt`. Any FAIL fails
  the workflow; install/launch failure exits immediately.

Dispatch input `strict_ads=true` turns ad no-fill NOTEs into FAILs (use it
once the AdMob app is linked/published and fill is expected).

Evidence artifact: `screenshots/` (numbered, in flow order), `ui/`
(uiautomator dumps), `logs/` (logcat + AdsInit excerpts with ad-unit/SDK
keys redacted, `native-ad-search.txt` when the native ad never rendered,
dumpsys package/activity, install output, device info), `summary.txt`,
and the proof APK itself.

Ads are never tapped, and the rewarded button is proved **visible**, not
clicked — clicking real ads from CI would be invalid traffic. The
launcher icon's distinctness is a visual check on `screenshots/01*.png`;
automation proves the label is on the launcher and the icon resource is in
the APK.

## Reading a first-run failure

1. **Build step, `Missing required signing secret(s): ...`** — the named
   org/repo secret is not available to this repo (or this is a fork PR).
   Nothing was built; there is no debug-signed fallback to clean up.
2. **`APK is DEBUG-signed`** — signing material existed but Gradle used the
   debug config; check `key.properties` generation in the build log above
   it. Do not ship that artifact.
3. **Emulator boot timeout / KVM** — runner/image issue, not the app;
   re-dispatch. The summary step says no `summary.txt` was produced.
4. **`[FAIL] launch`** — the onboarding never rendered in 60s, or it
   rendered with a FATAL in logcat. Open
   `screenshots/02-launch-failure.png` and
   `logs/logcat-launch-failure.txt` (FATAL lines first). A pid/focus
   reading that stays unreadable after retries is reported in the launch
   detail but does not fail a rendered, FATAL-free launch.
5. **A `[FAIL]` mid-flow** — the matching numbered screenshot + `ui/*.xml`
   show what was actually on screen; usually a copy change in
   `lib/core/l10n/strings.dart` (the script matches exact EN/AR/TR
   strings: e.g. `The dose, in the open`, `Open one more week free`,
   `The full twelve weeks`, `One lower offer`) or a consent/store
   dialog in the way.
6. **Ad NOTEs** — read the quoted `AdsInit` line: code 3 is no-fill
   (new/unlinked AdMob app, emulator traffic), `unconfigured` means the
   AdMob app id did not reach the build, `consentDenied` means the UMP
   form was refused. A silent ads path (no line at all) is a FAIL, by
   design. For `native_ad`, `logs/native-ad-search.txt` holds the wider
   AdMob/native logcat search behind the verdict.
7. **Paywall NOTE** — store-unreachable on the emulator; a real price
   needs Play products reachable from a signed-in device. A paywall FAIL
   means neither price nor the explicit error state appeared.
