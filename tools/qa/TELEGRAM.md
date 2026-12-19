# Telegram APK route for pelvicfloortrainer

Verified live via the GitHub token API on 2026-12-18 (read-only; nothing
was sent). Two separate pieces:

1. **Sending** happens from this app's own `android_release.yml`
   (`send_telegram` input) — but see the missing-script blocker below.
2. **Listing/deleting old APKs** happens in `RoidNet-Ai/ykstytdeneme`
   workflow `.github/workflows/telegram_organize.yml`, which runs
   `.github/scripts/telegram_organize.py` with the existing user session
   from CI secrets (`TELEGRAM_API_ID`, `TELEGRAM_API_HASH`,
   `TELEGRAM_SESSION`, `TELEGRAM_CHAT_ID` — names only; values are never
   printed by the script and must never be pasted anywhere).

## Blocker first: the send script is missing in this repo

`android_release.yml` sends only when `.github/scripts/send_to_telegram.py`
exists (`hashFiles(...) != ''` guard) — and it does **not** exist in this
tree or in live `RoidNet-Ai/pelvicfloortrainer` (contents API: 404,
2026-12-18). Dispatching with `send_telegram=true` today would build,
publish a GitHub Release, and **silently skip** the Telegram send.

Fix (outside the QA write scope, parent/owner action): add
`.github/scripts/send_to_telegram.py` with the sibling interface
(e.g. `RoidNet-Ai/dgsprep`): argv `<file_path> [caption]`, env
`TELEGRAM_API_ID/HASH/SESSION/CHAT_ID`, Telethon user session. Then the
route below works as written. The organize workflow in `ykstytdeneme`
cannot send; it only lists and deletes.

## 1. Send this app's APK (alone)

Dispatch `android_release.yml` in `RoidNet-Ai/pelvicfloortrainer`, ref
`main`, inputs exactly:

| Input | Value |
|---|---|
| `version_name` | `1.0.0` |
| `version_code` | `5` |
| `build_type` | `apk` |
| `send_telegram` | `true` |
| `telegram_note` | e.g. `emulator proof green` (optional extra caption line) |

API equivalent:
`POST /repos/RoidNet-Ai/pelvicfloortrainer/actions/workflows/android_release.yml/dispatches`
with body `{"ref":"main","inputs":{"version_name":"1.0.0","version_code":"5","build_type":"apk","send_telegram":true,"telegram_note":"..."}}`.

Notes that matter:

- The workflow rewrites `pubspec.yaml` version from the inputs, builds the
  signed arm64 release APK, creates a GitHub Release `v1.0.0-5`, then sends
  `build/app/outputs/flutter-apk/app-release.apk` with caption
  `🚀 pelvicfloortrainer v1.0.0+7 <telegram_note>`.
- The caption is load-bearing: the organizer groups APKs by the
  `🚀 <app>` caption prefix. An APK sent without it (filename
  `app-release.apk`) groups as `unknown-<message-id>` and will never be
  matched as this app's old build. Never send this app's APK with a
  different caption shape.
- Keep `version_name`/`version_code` equal to `pubspec.yaml` (`1.0.0+7`)
  unless deliberately bumping; the inputs win over the file.

## 2. List, delete this app's old APKs, verify one remains

Dispatch `telegram_organize.yml` in `RoidNet-Ai/ykstytdeneme`, ref `main`.
Inputs exactly (both are plain strings; `mode` is not a choice input):

| Input | Type | List run | Delete run |
|---|---|---|---|
| `mode` | string, required, default `list` | `list` | `delete` |
| `ids` | string, optional, default `""` | `""` | `"<mid1>,<mid2>,..."` comma-separated message ids |

API equivalent:
`POST /repos/RoidNet-Ai/ykstytdeneme/actions/workflows/telegram_organize.yml/dispatches`
with body `{"ref":"main","inputs":{"mode":"list","ids":""}}`
(delete: `{"mode":"delete","ids":"123,124"}`).

Order (owner rule: only the newest APK of the app stays in the group):

1. **Send the new APK first** (step 1), so the group is never left with
   zero builds of the app.
2. **List**: dispatch `mode=list`. Read the run log of the
   "Organize Telegram APK group" step. It scans up to 5000 messages and
   prints, per app: `APP <app> count=<n> keep=<newest-message-id>`, then
   `KEEP <mid> <date> <filename> | <caption>` for the newest and
   `DELETE_CANDIDATE <mid> ...` for every older one, ending with
   `DELETE_CANDIDATES <all-apps ids>` and `RESULT ok`.
3. **Delete only this app's old ones**: collect the `DELETE_CANDIDATE`
   message ids under `APP pelvicfloortrainer` only — do **not** paste the
   whole `DELETE_CANDIDATES` line unless cleaning every app is intended.
   Dispatch `mode=delete`, `ids="<those ids, comma-separated>"`. The log
   prints `DELETED <ids>` and `RESULT ok` (delete is revoke-for-everyone).
4. **Verify**: dispatch `mode=list` again. Done means the log shows
   `APP pelvicfloortrainer count=1 keep=<the new message id>` with a single
   `KEEP` line for `v1.0.0+7` and no `DELETE_CANDIDATE` under this app.

Failure lines to recognise in the log: `RESULT not_authorized` (the CI
user session is no longer logged in — owner action, do not re-enter
api_id/api_hash/session anywhere else) and `RESULT chat_not_found`
(`TELEGRAM_CHAT_ID` does not resolve to the group).
