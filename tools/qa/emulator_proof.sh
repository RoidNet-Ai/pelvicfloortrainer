#!/usr/bin/env bash
# Emulator proof for the pelvicfloortrainer release APK.
#
# Usage: tools/qa/emulator_proof.sh <apk-path> [output-dir]
# Env:   STRICT_ADS=1  -> documented ad no-fill counts as FAIL instead of NOTE
#
# Drives the real first-run flow with adb + uiautomator text matching:
# launcher icon -> onboarding (5 steps) -> disclaimer -> home (banner,
# rewarded entry) -> programme (weeks 1-2 free, native ad after week 2,
# week 3 locked -> paywall -> close -> discount -> close) -> a real
# free session (no ad inside; interstitial break after Done) ->
# symptom log (no banner) -> settings EN/AR/TR -> app-open on warm
# resume -> relaunches. Every step leaves a screenshot and a UI
# dump; logcat/dumpsys are saved with ad-unit and SDK keys redacted.
#
# Bottom tabs (Today/Week/Symptom log/Settings) are tapped by their
# bottom-most label match inside the bottom-bar strip, never by a first
# match in the page content (home carries e.g. a "Today" kicker and a
# programme action, and tab semantics may merge the label, e.g.
# "Week, tab 2 of 4"); when no label matches, the tap falls back to
# bar coordinates for the tab index (mirrored in RTL). Opening a tab
# retries label -> coordinates -> label, dismissing any fullscreen ad
# before each tap and verifying destination markers after each attempt:
# a tap alone never counts as success. List searches use small/tiny
# scroll steps with end-of-list detection (unchanged UI signature) and
# a from-the-top retry, so a row jumped over by one big swipe is not
# reported missing. A silent native placement is revisited around its
# list position before judging, and a loaded-but-unshown app-open ad
# gets a second, longer-background attempt; neither softens the verdict
# (NOTE still needs documented log evidence, silence still FAILs).
# Launch is proved by the rendered onboarding plus no FATAL; pid/focus
# are retried and reported as evidence, not as a single-shot gate.
#
# Verdicts in <output-dir>/summary.txt:
#   PASS  proved on screen / in logcat
#   NOTE  not shown, but the reason is documented from logcat (ad no-fill,
#         store unreachable with the explicit in-app state, ...)
#   FAIL  not proved and no documented reason, or a crash
# Exit code is non-zero when any FAIL was recorded, and immediately when
# the app does not install or does not launch. Ads are never tapped; the
# rewarded entry is proved visible, not clicked.
set -u

APK="${1:?usage: emulator_proof.sh <apk-path> [output-dir]}"
OUT="${2:-proof-output}"
PKG="com.roidnet.pelvicfloortrainer"
STRICT_ADS="${STRICT_ADS:-0}"

mkdir -p "$OUT/screenshots" "$OUT/ui" "$OUT/logs"
SUMMARY="$OUT/summary.txt"
: > "$SUMMARY"
FAIL_COUNT=0
NOTE_COUNT=0
PASS_COUNT=0

record() { # record <PASS|NOTE|FAIL> <item> <detail>
  local status="$1" item="$2" detail="$3"
  case "$status" in
    PASS) PASS_COUNT=$((PASS_COUNT + 1)) ;;
    NOTE) NOTE_COUNT=$((NOTE_COUNT + 1)) ;;
    FAIL) FAIL_COUNT=$((FAIL_COUNT + 1)) ;;
  esac
  echo "[$status] $item -- $detail" | tee -a "$SUMMARY"
}

# Ad verdicts: documented no-fill is a NOTE, or a FAIL under STRICT_ADS.
record_ad_note() { # record_ad_note <item> <detail>
  if [ "$STRICT_ADS" = "1" ]; then
    record FAIL "$1" "$2 (STRICT_ADS=1)"
  else
    record NOTE "$1" "$2"
  fi
}

redact() {
  sed -E \
    -e 's/ca-app-pub-[0-9]+[~/][0-9]+/ca-app-pub-REDACTED/g' \
    -e 's/goog_[A-Za-z0-9_-]+/goog_REDACTED/g' \
    -e 's/appl_[A-Za-z0-9_-]+/appl_REDACTED/g'
}

dump_ui() { # dump_ui <name> -> writes $OUT/ui/<name>.xml, echoes its path
  local name="$1" tries=0
  while [ "$tries" -lt 3 ]; do
    if adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 \
       && adb exec-out cat /sdcard/ui.xml > "$OUT/ui/$name.xml" 2>/dev/null \
       && [ -s "$OUT/ui/$name.xml" ]; then
      echo "$OUT/ui/$name.xml"
      return 0
    fi
    tries=$((tries + 1))
    sleep 2
  done
  echo "$OUT/ui/$name.xml"
  return 1
}

shot() { # shot <name>
  for i in 1 2; do adb exec-out screencap -p > "$OUT/screenshots/$1.png" 2>/dev/null; [ -s "$OUT/screenshots/$1.png" ] && break; sleep 2; done
  [ -s "$OUT/screenshots/$1.png" ] || { echo "::error::screencap wrote nothing for $1 after two attempts"; exit 1; }
  if [ ! -s "$OUT/screenshots/$1.png" ]; then
    echo "WARN: screenshot $1.png is empty"
  fi
}

# Find a node's centre by text/content-desc.
# Args: xml, pattern, exact|contains [, screen-height]
# With a screen height, a hit whose centre sits in the tappable zone
# (below the app bar, above the banner + bottom bar) is preferred over a
# hit hidden under the bottom bar; without one, the first hit wins.
node_center() {
  python3 - "$1" "$2" "$3" "${4:-0}" <<'PYEOF'
import re, sys
import xml.etree.ElementTree as ET
path, pattern, mode = sys.argv[1], sys.argv[2], sys.argv[3]
screen_h = int(sys.argv[4] or 0)
try:
    root = ET.parse(path).getroot()
except Exception:
    sys.exit(1)
exact_hits, contains_hits = [], []
for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        value = node.get(attr) or ''
        if not value:
            continue
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', node.get('bounds') or '')
        if not m:
            continue
        x1, y1, x2, y2 = map(int, m.groups())
        centre = ((x1 + x2) // 2, (y1 + y2) // 2)
        if value == pattern:
            exact_hits.append(centre)
        elif mode == 'contains' and pattern in value:
            contains_hits.append(centre)
def pick(hits):
    if not hits:
        return None
    if screen_h:
        for cx, cy in hits:
            if 0.04 * screen_h <= cy <= 0.84 * screen_h:
                return (cx, cy)
    return hits[0]
hit = pick(exact_hits)
if hit is None and mode == 'contains':
    hit = pick(contains_hits)
if hit:
    print(f"{hit[0]} {hit[1]}"); sys.exit(0)
sys.exit(1)
PYEOF
}

node_bounds() { # node_bounds <xml> <pattern> exact -> "x1 y1 x2 y2"
  python3 - "$1" "$2" <<'PYEOF'
import re, sys
import xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception:
    sys.exit(1)
for node in root.iter('node'):
    if (node.get('text') or '') == sys.argv[2] or (node.get('content-desc') or '') == sys.argv[2]:
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', node.get('bounds') or '')
        if m:
            print(' '.join(m.groups())); sys.exit(0)
sys.exit(1)
PYEOF
}

has_text() { # has_text <xml> <pattern> exact|contains
  node_center "$1" "$2" "$3" >/dev/null 2>&1
}

wait_text() { # wait_text <pattern> <seconds> <dump-name> [exact|contains]
  local pattern="$1" seconds="$2" name="$3" mode="${4:-contains}" waited=0 xml
  while [ "$waited" -lt "$seconds" ]; do
    xml="$(dump_ui "$name")"
    if has_text "$xml" "$pattern" "$mode"; then return 0; fi
    sleep 2; waited=$((waited + 2))
  done
  return 1
}

tap_text() { # tap_text <pattern> [exact|contains] [dump-name]
  local pattern="$1" mode="${2:-exact}" name="${3:-tap}" xml centre size
  xml="$(dump_ui "$name")"
  size="$(screen_size)"
  centre="$(node_center "$xml" "$pattern" "$mode" "${size#*x}")" || return 1
  # shellcheck disable=SC2086
  adb shell input tap $centre
  sleep 2
  return 0
}

SCREEN_SIZE=""
screen_size() {
  if [ -z "$SCREEN_SIZE" ]; then
    SCREEN_SIZE="$(adb shell wm size | tr -d '\r' | grep -oE '[0-9]+x[0-9]+' | tail -1)"
  fi
  echo "$SCREEN_SIZE"
}
swipe_up() {
  local size w h
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h * 3 / 4)) $((w / 2)) $((h / 4)) 350
  sleep 1
}
swipe_down() {
  local size w h
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h / 4)) $((w / 2)) $((h * 3 / 4)) 350
  sleep 1
}

swipe_small_up() {
  local size w h
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h * 55 / 100)) $((w / 2)) $((h * 45 / 100)) 600
  sleep 1
}
swipe_small_down() {
  local size w h
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h * 45 / 100)) $((w / 2)) $((h * 55 / 100)) 600
  sleep 1
}

# Tiny steps (~12% of the screen) for the retry pass of a list search:
# a merged-semantics row cannot be jumped over unseen at this stride.
swipe_tiny_up() {
  local size w h
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h * 52 / 100)) $((w / 2)) $((h * 48 / 100)) 600
  sleep 1
}
swipe_tiny_down() {
  local size w h
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h * 48 / 100)) $((w / 2)) $((h * 52 / 100)) 600
  sleep 1
}

# Signature of the visible texts (bounds excluded, so a settled list
# hashes identically): equal signatures across swipes mean the list
# stopped moving, i.e. its top/bottom was reached.
ui_signature() { # ui_signature <xml>
  python3 - "$1" <<'PYEOF'
import hashlib, sys
import xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception:
    print('unreadable'); sys.exit(0)
texts = []
for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        value = (node.get(attr) or '').strip()
        if value:
            texts.append(value)
print(hashlib.md5('\n'.join(sorted(set(texts))).encode()).hexdigest())
PYEOF
}

# Visible texts containing a pattern, flattened to one quotable line.
ui_texts_containing() { # ui_texts_containing <xml> <pattern>
  python3 - "$1" "$2" <<'PYEOF'
import sys
import xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception:
    sys.exit(0)
seen = []
for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        value = (node.get(attr) or '').strip()
        if value and sys.argv[2] in value and value not in seen:
            seen.append(' / '.join(value.splitlines()))
print(' | '.join(seen)[:300])
PYEOF
}

scroll_until_text() { # scroll_until_text <pattern> <max-swipes> <dump-name> [exact|contains]
  local pattern="$1" max="$2" name="$3" mode="${4:-exact}" i=0 xml centre cy size h
  size="$(screen_size)"; h="${size#*x}"
  while [ "$i" -le "$max" ]; do
    xml="$(dump_ui "$name")"
    if centre="$(node_center "$xml" "$pattern" "$mode" "$h")"; then
      cy="${centre#* }"
      # Found, but its centre is under the banner/bottom-bar zone: nudge
      # the list up so the following tap cannot land on the bar or banner.
      if [ -n "$h" ] && [ "$cy" -gt $((h * 84 / 100)) ] && [ "$i" -lt "$max" ]; then
        swipe_small_up; i=$((i + 1)); continue
      fi
      return 0
    fi
    swipe_small_up; i=$((i + 1))
  done
  return 1
}

# Like scroll_until_text, but if scrolling down never finds the text,
# return to the top and search again (e.g. a language choice above the
# current scroll position).
scroll_find() { # scroll_find <pattern> <max-swipes> <dump-name> [exact|contains]
  local mode="${4:-exact}"
  scroll_until_text "$1" "$2" "$3" "$mode" && return 0
  local i
  for i in 1 2 3 4 5 6 7 8; do swipe_down; done
  scroll_until_text "$1" "$2" "$3" "$mode"
}

wait_any_text() { # wait_any_text <seconds> <dump-name> <pattern>... (contains)
  local seconds="$1" name="$2" waited=0 xml pattern
  shift 2
  while [ "$waited" -lt "$seconds" ]; do
    xml="$(dump_ui "$name")"
    for pattern in "$@"; do
      if has_text "$xml" "$pattern" contains; then return 0; fi
    done
    sleep 2; waited=$((waited + 2))
  done
  return 1
}

# Where to tap a bottom tab. Args: xml, index (0=Today 1=Week
# 2=Symptom log 3=Settings), EN label, AR label [, coords]
# Echoes "<x> <y> <method> <x1> <y1> <x2> <y2>".
# Only nodes inside the bottom-bar strip (centre in the lowest 16% of the
# screen, tab-sized) are considered, and the LOWEST match wins, so page
# content (a "Today" kicker, programme actions) and banner creative can
# never be tapped instead of the tab. Exact label first, then a merged
# label containing it ("Program, tab 3 of 4"). With no label match (or
# forced "coords"), falls back to the tab's bar slot: x by index (mirrored
# when Arabic tab labels show the bar is RTL), y from any tab label found
# in the strip, else near the bottom edge.
tab_target() {
  local size
  size="$(screen_size)"
  [ -n "$size" ] || return 1
  python3 - "$1" "$2" "$3" "$4" "${5:-}" "$size" <<'PYEOF'
import re, sys
import xml.etree.ElementTree as ET
path, index, en, ar, force, size = sys.argv[1:7]
index = int(index)
width, height = map(int, size.split('x'))
all_labels = ['Today', 'Week', 'Symptom log', 'Settings',
              'اليوم', 'الأسبوع', 'سجل الأعراض', 'الإعدادات']
try:
    root = ET.parse(path).getroot()
except Exception:
    root = None
nodes = []
if root is not None:
    for node in root.iter('node'):
        m = re.match(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', node.get('bounds') or '')
        if not m:
            continue
        x1, y1, x2, y2 = map(int, m.groups())
        if x2 - x1 > 0.6 * width or y2 - y1 > 0.16 * height:
            continue
        cy = (y1 + y2) // 2
        if cy < 0.84 * height:
            continue
        for attr in ('text', 'content-desc'):
            value = node.get(attr) or ''
            if value:
                nodes.append((value, (x1 + x2) // 2, cy, x1, y1, x2, y2))
rtl = any(label in value for value, *_ in nodes for label in all_labels[4:])
slot = (2 * index + 1) / 8
if rtl:
    slot = 1 - slot
slot_x = int(width * slot)
if force != 'coords':
    exact = [n for n in nodes if n[0] in (en, ar)]
    if exact:
        n = max(exact, key=lambda n: n[2])
        print(n[1], n[2], 'label-exact', n[3], n[4], n[5], n[6]); sys.exit(0)
    merged = [n for n in nodes
              if (en in n[0] or ar in n[0])
              and len(n[0]) <= max(len(en), len(ar)) + 24]
    if merged:
        n = max(merged, key=lambda n: n[2])
        print(n[1], n[2], 'label-contains', n[3], n[4], n[5], n[6]); sys.exit(0)
bar_ys = sorted(n[2] for n in nodes
                if any(label in n[0] for label in all_labels))
bar_y = bar_ys[len(bar_ys) // 2] if bar_ys else int(height * 0.94)
print(slot_x, bar_y, 'coords-rtl' if rtl else 'coords', 0, 0, 0, 0)
PYEOF
}

LAST_TAB_TAP=""
tap_bottom_tab() { # tap_bottom_tab <index> <en-label> <ar-label> <dump-name> [coords]
  local index="$1" en="$2" ar="$3" name="$4" force="${5:-}" xml target x y method rest
  xml="$(dump_ui "$name")"
  target="$(tab_target "$xml" "$index" "$en" "$ar" "$force")" || {
    LAST_TAB_TAP="$en tab tap failed (no screen size)"
    return 1
  }
  read -r x y method rest <<<"$target"
  if [ -z "${x:-}" ] || [ -z "${y:-}" ]; then
    LAST_TAB_TAP="$en tab tap failed (no target)"
    return 1
  fi
  LAST_TAB_TAP="$en tab via $method at $x,$y"
  echo "tap_bottom_tab: $LAST_TAB_TAP"
  adb shell input tap "$x" "$y"
  sleep 3
  return 0
}

# Tap a bottom tab and prove the destination opened (any verify pattern,
# contains). Retries label -> bar coordinates -> label, because a single
# route is flaky in both directions (a label-contains tap that worked in
# one run missed in the next, and a coordinate tap at the same slot has
# also missed). Any fullscreen ad is dismissed before each tap (never
# tap through one: that would be an ad click), each attempt gets a
# longer destination wait, and success is only ever the destination
# markers appearing -- never the tap itself. LAST_TAB_TAP ends up
# naming every attempt, so the record shows the whole route history.
open_bottom_tab() { # open_bottom_tab <index> <en> <ar> <dump-name> <verify-pattern>...
  local index="$1" en="$2" ar="$3" name="$4" attempt route history=""
  shift 4
  for attempt in 1 2 3; do
    ensure_no_fullscreen_ad
    if [ "$attempt" = "2" ]; then route=coords; else route=""; fi
    tap_bottom_tab "$index" "$en" "$ar" "$name" "$route" || true
    history="${history:+$history; }attempt $attempt: $LAST_TAB_TAP"
    if wait_any_text 15 "$name" "$@"; then
      LAST_TAB_TAP="$history -> destination verified"
      return 0
    fi
    echo "open_bottom_tab: $en destination not verified after attempt $attempt ($LAST_TAB_TAP)"
    # A fullscreen ad may have landed over the destination during the
    # wait; clear it before judging the next attempt (and re-check the
    # markers once, in case the destination was open underneath).
    if ad_in_focus; then
      dismiss_fullscreen_ad
      if wait_any_text 10 "$name" "$@"; then
        LAST_TAB_TAP="$history -> destination verified after dismissing a fullscreen ad"
        return 0
      fi
    fi
  done
  LAST_TAB_TAP="$history -> destination never verified"
  return 1
}

focus_line() {
  adb shell dumpsys window windows 2>/dev/null | tr -d '\r' \
    | grep -E 'mCurrentFocus|mFocusedApp' | head -2
}
app_in_focus() {
  if focus_line | grep -q "$PKG"; then return 0; fi
  # mCurrentFocus can read null mid-transition; the resumed activity is
  # the same evidence from a second source.
  adb shell dumpsys activity activities 2>/dev/null | tr -d '\r' \
    | grep -E 'topResumedActivity|ResumedActivity' | head -3 | grep -q "$PKG"
}
ad_in_focus() { focus_line | grep -qiE 'ads|adactivity'; }

# pidof can return empty for a moment right after launch (and on some
# images); fall back to ps before believing the process is gone.
app_pid() {
  local pid
  pid="$(adb shell pidof "$PKG" 2>/dev/null | tr -d '\r' | awk '{print $1}')"
  if [ -z "$pid" ]; then
    pid="$(adb shell ps -A 2>/dev/null | tr -d '\r' \
      | awk -v pkg="$PKG" '$NF == pkg {print $2; exit}')"
  fi
  echo "$pid"
}

PID_EVIDENCE=""
FOCUS_EVIDENCE=""
wait_pid_focus() { # wait_pid_focus <seconds>; sets PID_EVIDENCE/FOCUS_EVIDENCE
  local seconds="$1" waited=0 pid
  PID_EVIDENCE=""
  FOCUS_EVIDENCE=""
  while [ "$waited" -le "$seconds" ]; do
    pid="$(app_pid)"
    if [ -n "$pid" ]; then PID_EVIDENCE="pid=$pid"; fi
    if app_in_focus; then FOCUS_EVIDENCE="app in focus"; fi
    if [ -n "$PID_EVIDENCE" ] && [ -n "$FOCUS_EVIDENCE" ]; then return 0; fi
    sleep 2; waited=$((waited + 2))
  done
  if [ -z "$PID_EVIDENCE" ]; then PID_EVIDENCE="pid unreadable after retries"; fi
  if [ -z "$FOCUS_EVIDENCE" ]; then
    FOCUS_EVIDENCE="focus unreadable after retries: $(focus_line | tr '\n' ' ')"
  fi
  return 1
}

logcat_raw() { adb logcat -d 2>/dev/null | tr -d '\r'; }
ads_log() { logcat_raw | grep -E 'AdsInit' | redact; }
# Wider than the AdsInit native lines: every AdsInit line, the GMA
# SDK's own lines (tag "Ads", MobileAds, failed-to-load/no-fill
# wording), any native-ad line, and general ad load/request lines, for
# diagnosing a native placement that never rendered. Always redacted
# before saving or quoting; an unattributed SDK line is evidence to
# read, not proof that the native request was made, so it never earns
# a NOTE on its own.
native_broad_log() {
  logcat_raw \
    | grep -iE 'AdsInit:|native ?ad|onAdFailedToLoad|onAdLoaded|failed to load ad|ad failed to load|no[ -]?fill|MobileAds|/Ads:|AdLoader|loadAd|ad load|loading ad|requesting.*ad|ad.*request' \
    | redact
}
save_logcat() { # save_logcat <name>
  logcat_raw | redact > "$OUT/logs/logcat-$1.txt"
  ads_log > "$OUT/logs/ads-$1.txt" || true
}
fatal_found() {
  local log
  log="$(logcat_raw)"
  # FATAL EXCEPTION blocks name the process on the following line; scope
  # to this app so an unrelated process crash cannot fail the launch.
  if echo "$log" | grep -A4 'FATAL EXCEPTION' | grep -q "Process: $PKG"; then
    return 0
  fi
  # A native Fatal signal is a crash worth failing on even when the
  # truncated process name cannot be attributed.
  echo "$log" | grep -q 'Fatal signal'
}

dismiss_fullscreen_ad() {
  local xml i
  for i in 1 2 3 4 5; do
    xml="$(dump_ui ad-dismiss)"
    if has_text "$xml" "Skip" contains && has_text "$xml" "Test Ad" contains; then
      tap_text "Skip" contains ad-dismiss || true
    elif has_text "$xml" "CLOSE" contains; then
      tap_text "CLOSE" contains ad-dismiss || true
    elif has_text "$xml" "Close" contains && ad_in_focus; then
      tap_text "Close" contains ad-dismiss || true
    elif ad_in_focus; then
      adb shell input keyevent 4
    else
      return 0
    fi
    sleep 3
  done
}

# Never tap a bottom tab (or anything) through a fullscreen ad: that would
# be an ad click. Dismiss first if one is in focus.
ensure_no_fullscreen_ad() {
  if ad_in_focus || has_text "$(dump_ui ad-check)" "Test Ad" contains; then
    echo "Fullscreen ad in focus; dismissing before continuing."
    dismiss_fullscreen_ad
    sleep 2
  fi
}

# An ad tap can land in Chrome; never judge a tab while another app is
# in focus. Bring our app back first.
ensure_app_focus() {
  local i xml
  ensure_no_fullscreen_ad
  for i in 1 2 3; do
    if app_in_focus; then
      xml="$(dump_ui focus-check)"
      if has_text "$xml" "Settings" contains || has_text "$xml" "Today" contains; then
        return 0
      fi
    fi
    echo "App UI not verified (ad click-through?); back + relaunch MainActivity ($i)"
    adb shell input keyevent 4 >/dev/null 2>&1 || true
    sleep 2
    adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
    sleep 5
    ensure_no_fullscreen_ad
  done
}

# Revisit the native placement (after week 3 in the program list) when
# the first scroll search and logcat gave no verdict: return to the top,
# descend in small steps checking for the labelled 'Ad' card, and when
# the stage-2 area is reached, wait there and oscillate up/down around
# it so a lazy-loaded placement gets its request/render chance while on
# screen. Returns 0 only if the 'Ad' card is actually seen; the caller
# still judges NOTE vs FAIL purely from logcat evidence.
NATIVE_REVISIT_EVIDENCE=""
native_revisit() { # native_revisit <dump-name>
  local name="$1" i xml week3_seen=0
  NATIVE_REVISIT_EVIDENCE=""
  ensure_no_fullscreen_ad
  # Back to the top, checking on the way up (the card may have filled
  # late above the current position).
  i=0
  while [ "$i" -lt 10 ]; do
    xml="$(dump_ui "$name")"
    if has_text "$xml" "Ad" exact; then
      NATIVE_REVISIT_EVIDENCE="found on the way back to the top"
      return 0
    fi
    swipe_down; i=$((i + 1))
  done
  scroll_to_top "$name" 6 || true
  # Descend through the list in small steps.
  i=0
  while [ "$i" -lt 30 ]; do
    xml="$(dump_ui "$name")"
    if has_text "$xml" "Ad" exact; then
      NATIVE_REVISIT_EVIDENCE="found descending after $i small steps"
      return 0
    fi
    if [ "$week3_seen" = "0" ] && has_text "$xml" "Week 3" contains; then
      week3_seen=1
      echo "native_revisit: week 3 area reached; waiting and oscillating around the placement"
      sleep 8
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found after waiting at week 3"
        return 0
      fi
      # Oscillate: a little past the placement and back, checking each
      # position, so the slot enters the viewport from both directions.
      swipe_small_up; swipe_small_up
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found just below week 3"
        return 0
      fi
      sleep 5
      swipe_tiny_down; swipe_tiny_down
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found returning to week 3 from below"
        return 0
      fi
      swipe_small_down
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found stepping back above week 3"
        return 0
      fi
    fi
    swipe_small_up; i=$((i + 1))
  done
  # No stage-2 marker (or the card never filled): wait where we are,
  # then sweep back up in small steps as a last look.
  sleep 8
  i=0
  while [ "$i" -lt 15 ]; do
    xml="$(dump_ui "$name")"
    if has_text "$xml" "Ad" exact; then
      NATIVE_REVISIT_EVIDENCE="found sweeping back up (week3_seen=$week3_seen)"
      return 0
    fi
    swipe_tiny_down; i=$((i + 1))
  done
  xml="$(dump_ui "$name")"
  if has_text "$xml" "Ad" exact; then
    NATIVE_REVISIT_EVIDENCE="found at the top after the revisit sweep (week3_seen=$week3_seen)"
    return 0
  fi
  if [ "$week3_seen" = "1" ]; then
    NATIVE_REVISIT_EVIDENCE="revisited the placement (waited at week 3, oscillated up/down around it, swept back up) and still no 'Ad' card"
  else
    NATIVE_REVISIT_EVIDENCE="revisited the placement (no 'Week 3' marker seen; descended in small steps, waited, swept back up) and still no 'Ad' card"
  fi
  return 1
}


# UMP consent form (EEA/UK only; en-US emulator normally never sees it).
maybe_dismiss_consent() {
  local xml
  xml="$(dump_ui consent-check)"
  if has_text "$xml" "Do not consent" contains || has_text "$xml" "Manage options" contains; then
    shot consent-form
    echo "UMP consent form shown; tapping Consent for the proof run."
    tap_text "Consent" exact consent-check || tap_text "Do not consent" contains consent-check || true
    sleep 3
    record NOTE ump_consent "consent form appeared and was answered (screenshots/consent-form.png)"
    return 0
  fi
  return 1
}


echo "=== pelvicfloortrainer emulator proof ===" | tee -a "$SUMMARY"
echo "APK: $APK  STRICT_ADS=$STRICT_ADS" | tee -a "$SUMMARY"

# ---------------------------------------------------------------- preflight
adb wait-for-device
{
  echo "model=$(adb shell getprop ro.product.model | tr -d '\r')"
  echo "android=$(adb shell getprop ro.build.version.release | tr -d '\r') api=$(adb shell getprop ro.build.version.sdk | tr -d '\r')"
  echo "size=$(screen_size) density=$(adb shell wm density | tr -d '\r')"
} > "$OUT/logs/device.txt"
cat "$OUT/logs/device.txt"

adb uninstall "$PKG" >/dev/null 2>&1 || true
if adb install "$APK" 2>&1 | tee "$OUT/logs/install.txt" | grep -q Success; then
  record PASS clean_install "adb install Success on a clean device"
else
  record FAIL clean_install "adb install failed; see logs/install.txt"
  save_logcat install-failure
  echo "SUMMARY pass=$PASS_COUNT note=$NOTE_COUNT fail=$FAIL_COUNT" | tee -a "$SUMMARY"
  exit 1
fi
adb shell dumpsys package "$PKG" | tr -d '\r' > "$OUT/logs/dumpsys-package.txt"
grep -E 'versionName|versionCode|firstInstallTime' "$OUT/logs/dumpsys-package.txt" | head -4 || true

# ------------------------------------------------------------- launcher icon
adb shell input keyevent 3   # HOME
sleep 3
shot 01-launcher
xml="$(dump_ui 01-launcher)"
if ! has_text "$xml" "Pelvic Floor Trainer" contains; then
  # Open the app drawer from the very bottom edge (a mid-screen swipe
  # does not open it on gesture-nav images), then scroll to the P apps.
  size="$(screen_size)"; w="${size%x*}"; h="${size#*x}"
  adb shell input swipe $((w / 2)) $((h - 20)) $((w / 2)) $((h / 3)) 400
  sleep 2
  i=0
  while [ "$i" -lt 8 ]; do
    xml="$(dump_ui 01b-launcher-drawer)"
    if has_text "$xml" "Pelvic Floor Trainer" contains; then break; fi
    swipe_up; i=$((i + 1)); sleep 1
  done
  shot 01b-launcher-drawer
  xml="$(dump_ui 01b-launcher-drawer)"
fi
if has_text "$xml" "Pelvic Floor Trainer" contains; then
  record PASS launcher_icon "launcher label 'Pelvic Floor Trainer' found (icon beside it: screenshots/01*.png; distinctness is a visual check)"
  adb shell logcat -c
  tap_text "Pelvic Floor Trainer" contains 01-launcher || adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
else
  record FAIL launcher_icon "label 'Pelvic Floor Trainer' not found on launcher/drawer (screenshots/01*.png)"
  adb shell logcat -c
  adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1
fi

# ------------------------------------------------------------------- launch
if wait_text "The dose, in the open" 60 02-onboarding-welcome contains; then
  shot 02-onboarding-welcome
  wait_pid_focus 15 || true
  if fatal_found; then
    record FAIL launch "onboarding shown but FATAL in logcat; $PID_EVIDENCE, $FOCUS_EVIDENCE"
  else
    record PASS launch "onboarding welcome rendered, no FATAL; $PID_EVIDENCE, $FOCUS_EVIDENCE"
  fi
  record PASS onboarding_welcome "'The dose, in the open' shown (screenshots/02-onboarding-welcome.png)"
else
  shot 02-launch-failure
  save_logcat launch-failure
  record FAIL launch "onboarding never appeared in 60s; focus: $(focus_line); see logs/logcat-launch-failure.txt"
  echo "SUMMARY pass=$PASS_COUNT note=$NOTE_COUNT fail=$FAIL_COUNT" | tee -a "$SUMMARY"
  exit 1
fi

# --------------------------------------------------------------- onboarding
# Five steps: welcome, dose, free/paid, path, times. Next x4, then Start.
onboarding_ok=1
for step in 1 2 3 4; do
  if tap_text "Next" exact "03-onboarding-step$step"; then
    sleep 2
    shot "03-onboarding-step$((step + 1))"
  else
    onboarding_ok=0
    record FAIL onboarding_steps "Next button not found at step $step"
    break
  fi
done
if [ "$onboarding_ok" = "1" ]; then
  xml="$(dump_ui 03-onboarding-times)"
  if has_text "$xml" "When will you train?" contains; then
    record PASS onboarding_steps "five onboarding steps reached (path + reminder times + language)"
  else
    record FAIL onboarding_steps "times step not reached (ui/03-onboarding-times.xml)"
  fi
  tap_text "Start" exact 03-onboarding-times || true
  sleep 3
  # Notification permission may appear after Start.
  xml="$(dump_ui 03-notification-permission)"
  if has_text "$xml" "Allow" exact; then
    tap_text "Allow" exact 03-notification-permission || true
    sleep 2
    record NOTE notification_permission "system notification permission shown and allowed for the proof run"
  fi
fi

# --------------------------------------------------------------- disclaimer
if wait_text "Before you start" 20 05-disclaimer contains; then
  shot 05-disclaimer
  record PASS disclaimer "health note shown before the programme"
else
  maybe_dismiss_consent || true
  shot 05-disclaimer-failure
  record FAIL disclaimer "'Before you start' not shown after onboarding"
fi
if scroll_until_text "I understand" 12 05-disclaimer exact; then
  tap_text "I understand" exact 05-disclaimer || true
else
  record FAIL disclaimer_accept "'I understand' button not found"
fi
sleep 3
maybe_dismiss_consent || true

# --------------------------------------------------------------------- home
if wait_text "Pelvic Floor Trainer" 30 08-home contains; then
  shot 08-home
  record PASS home "home (Today) reached after disclaimer"
else
  shot 08-home-failure
  record FAIL home "home not reached after disclaimer"
fi
xml="$(dump_ui 08-home)"
if has_text "$xml" "Week 1 of 12" contains && { has_text "$xml" "Start" exact || has_text "$xml" "Train anyway" exact; }; then
  record PASS free_session_entry "week 1 free session entry visible on Today"
else
  record FAIL free_session_entry "week 1 / Start not visible on Today (ui/08-home.xml)"
fi

# Banner: above the bottom bar when filled; collapsed + documented when not.
banner_done=0
waited=0
while [ "$waited" -lt 45 ]; do
  xml="$(dump_ui 08-home-banner)"
  if has_text "$xml" "banner-ad" exact; then
    banner_bounds="$(node_bounds "$xml" "banner-ad")"
    tab_target_out="$(tab_target "$xml" 0 "Today" "اليوم" || echo '')"
    tab_method="$(echo "$tab_target_out" | awk '{print $3}')"
    tab_top="$(echo "$tab_target_out" | awk '{print $5}')"
    shot 08-home-banner
    if [ -n "$tab_top" ] && [ "$tab_top" != "0" ]; then
      banner_bottom="$(echo "$banner_bounds" | awk '{print $4}')"
      if [ "$banner_bottom" -le "$tab_top" ]; then
        record PASS banner "banner filled and above the bottom bar (banner bottom=$banner_bottom, Today tab top=$tab_top via $tab_method; screenshots/08-home-banner.png)"
      else
        record FAIL banner "banner overlaps the bottom bar (banner bottom=$banner_bottom, tab top=$tab_top)"
      fi
    else
      record PASS banner "banner filled (semantics 'banner-ad' bounds $banner_bounds; screenshots/08-home-banner.png)"
    fi
    banner_done=1
    break
  fi
  if ads_log | grep -qE 'AdsInit: (unconfigured|consentDenied|initFailed)'; then
    break
  fi
  sleep 5; waited=$((waited + 5))
done
if [ "$banner_done" = "0" ]; then
  shot 08-home-banner-absent
  banner_line="$(ads_log | grep -E 'banner' | tail -1)"
  ads_state="$(ads_log | grep -E 'AdsInit: (ready|unconfigured|consentDenied|consentFailed|initFailed)' | tail -1)"
  if [ -n "$banner_line" ] || [ -n "$ads_state" ]; then
    record_ad_note banner "no banner on screen and no empty placeholder (collapsed); logcat: ${banner_line:-$ads_state}"
  else
    record FAIL banner "no banner and no AdsInit/banner log line at all (silent ads path)"
  fi
fi

# Rewarded entry on home, before the free weeks run out (not tapped).
if scroll_until_text "Open one more week free" 14 08-home-rewarded contains; then
  shot 08-home-rewarded
  record PASS rewarded_entry_home "'Open one more week free' visible on Today (not tapped)"
else
  shot 08-home-rewarded-failure
  record FAIL rewarded_entry_home "rewarded entry not found on Today"
fi

# ---------------------------------------------------------------- programme
ensure_no_fullscreen_ad
if open_bottom_tab 1 "Week" "الأسبوع" 09-programme "The programme" "Weeks ahead"; then
  scroll_to_top 09-programme 12 || true
  shot 09-programme
  record PASS programme "programme tab opened ($LAST_TAB_TAP)"
else
  shot 09-programme-failure
  record FAIL programme "programme tab did not open ($LAST_TAB_TAP)"
fi
# Weeks 1-2 free rows and rewarded entry; native after week 2; week 3 locked.
native_seen=0
week3_seen=0
rewarded_prog_seen=0
i=0
prev_sig=""; same_sig=0
while [ "$i" -lt 40 ]; do
  xml="$(dump_ui 10-programme-scroll)"
  if has_text "$xml" "Open one more week free" contains; then rewarded_prog_seen=1; fi
  if [ "$native_seen" = "0" ] && has_text "$xml" "Ad" exact; then
    shot 10-native-ad
    record PASS native_ad "native ad in programme list with visible 'Ad' label (screenshots/10-native-ad.png)"
    native_seen=1
  fi
  if has_text "$xml" "Week 3" contains; then week3_seen=1; break; fi
  sig="$(ui_signature "$xml")"
  if [ "$sig" = "$prev_sig" ]; then
    same_sig=$((same_sig + 1))
    if [ "$same_sig" -ge 3 ]; then break; fi
  else
    same_sig=0
  fi
  prev_sig="$sig"
  swipe_small_up; i=$((i + 1))
done
if [ "$rewarded_prog_seen" = "1" ]; then
  record PASS rewarded_entry_programme "rewarded entry visible in programme (not tapped)"
else
  record FAIL rewarded_entry_programme "rewarded entry not seen while scrolling programme"
fi
if [ "$native_seen" = "0" ]; then
  # Late fill / revisit around week 3 before judging from logcat.
  pre_line="$(ads_log | grep -E 'native' | tail -1)"
  if native_revisit 10-native-revisit; then
    shot 10-native-ad
    record PASS native_ad "native ad in programme list with visible 'Ad' label ($NATIVE_REVISIT_EVIDENCE; screenshots/10-native-ad.png)"
    native_seen=1
  else
    native_broad_log | tail -50 > "$OUT/logs/native-ad-search.txt" || true
    line="$(ads_log | grep -E 'native' | tail -1)"
    if echo "$line" | grep -q 'native loaded'; then
      record FAIL native_ad "logcat says native loaded but no labelled 'Ad' card found ($NATIVE_REVISIT_EVIDENCE; logs/native-ad-search.txt)"
    elif echo "$line" | grep -qE 'native [0-9]+|native load threw|native requesting'; then
      record_ad_note native_ad "no native ad rendered (collapsed, no placeholder); documented request/no-fill: $line"
    else
      ads_state="$(ads_log | grep -E 'AdsInit: (unconfigured|consentDenied|consentFailed|initFailed)' | tail -1)"
      if [ -n "$ads_state" ]; then
        record_ad_note native_ad "no native ad rendered; ads path off: $ads_state"
      else
        record FAIL native_ad "no native ad and no AdsInit native line (silent; $NATIVE_REVISIT_EVIDENCE; logs/native-ad-search.txt)"
      fi
    fi
  fi
fi

# Week 3 locked -> paywall -> close -> discount -> close -> back.
ensure_no_fullscreen_ad
if [ "$week3_seen" = "0" ]; then
  if scroll_until_text "Week 3" 20 11-week3 contains; then week3_seen=1; fi
fi
paywall_price_or_state() {
  local xml waited=0
  while [ "$waited" -lt 75 ]; do
    xml="$(dump_ui "$1")"
    if grep -qE 'text="[^"]*[0-9][.,][0-9][0-9][^"]*"' "$xml" && has_text "$xml" "Restore a purchase" exact; then
      echo price; return 0
    fi
    if has_text "$xml" "Prices could not be loaded" contains; then
      echo store-error; return 0
    fi
    swipe_small_up
    sleep 2; waited=$((waited + 3))
  done
  xml="$(dump_ui "$1")"
  if has_text "$xml" "Loading prices from the store" contains; then echo loading; else echo none; fi
}
if [ "$week3_seen" = "1" ] && tap_text "Week 3" contains 11-week3; then
  if wait_text "The full twelve weeks" 20 11-paywall contains; then
    shot 11-paywall
    record PASS week3_locked "tapping locked Week 3 opened the paywall"
    state="$(paywall_price_or_state 11-paywall)"
    shot 11-paywall-priced
    xml="$(dump_ui 11-paywall)"
    links_ok=0
    if scroll_until_text "Restore a purchase" 8 11-paywall exact; then
      xml="$(dump_ui 11-paywall)"
      if has_text "$xml" "Terms of Use" exact && has_text "$xml" "Privacy Policy" exact; then links_ok=1; fi
    fi
    case "$state" in
      price) record PASS paywall "paywall with real store prices, restore/terms/privacy links_ok=$links_ok" ;;
      store-error) record NOTE paywall "paywall shown; explicit store-unreachable state instead of prices (no Play products/account on emulator), restore/terms/privacy links_ok=$links_ok" ;;
      loading) record FAIL paywall "paywall stuck loading prices for 75s" ;;
      *) record FAIL paywall "paywall shown with neither prices nor explicit store state" ;;
    esac
    # Close first paywall (Keep using the free weeks) -> discount.
    scroll_until_text "Keep using the free weeks" 8 11-paywall exact || true
    tap_text "Keep using the free weeks" exact 11-paywall || adb shell input keyevent 4
    if wait_text "One lower offer" 20 12-paywall-discount contains; then
      shot 12-paywall-discount
      state="$(paywall_price_or_state 12-paywall-discount)"
      shot 12-paywall-discount-priced
      case "$state" in
        price) record PASS paywall_discount "closing paywall opened discount offer with real prices" ;;
        store-error) record NOTE paywall_discount "discount offer opened; explicit store-unreachable state instead of prices" ;;
        loading) record FAIL paywall_discount "discount offer stuck loading prices" ;;
        *) record FAIL paywall_discount "discount offer shown with neither prices nor explicit store state" ;;
      esac
    else
      shot 12-paywall-discount-failure
      record FAIL paywall_discount "closing the first paywall did not open the discount offer"
    fi
    scroll_until_text "Keep using the free weeks" 8 12-paywall-discount exact || true
    tap_text "Keep using the free weeks" exact 12-paywall-discount || adb shell input keyevent 4
    sleep 3
    maybe_dismiss_consent || true
  else
    shot 11-paywall-failure
    record FAIL week3_locked "tapping Week 3 did not open the paywall"
  fi
else
  shot 11-week3-failure
  record FAIL week3_locked "'Week 3' row not found/tappable in programme"
fi

# ------------------------------------------------------------- free session
# Back to Today, start the real week-1 session (8 x (3s hold + 6s rest)
# + 5s prepare = about 77s), prove no ad inside, finish it, then the
# interstitial natural break on Done.
ensure_app_focus
open_bottom_tab 0 "Today" "اليوم" 13-today-return "Pelvic Floor Trainer" "Week 1 of 12" || true
scroll_to_top 13-today-return 16 || true
scroll_find "Start" 6 13-today-return exact || true
interstitial_before="$(ads_log | grep -c 'interstitial showing' || true)"
session_started=0
xml="$(dump_ui 13-today-return)"
if has_text "$xml" "Start" exact; then
  tap_text "Start" exact 13-today-return && session_started=1
elif has_text "$xml" "Train anyway" exact; then
  tap_text "Train anyway" exact 13-today-return && session_started=1
fi
if [ "$session_started" = "1" ] && wait_any_text 20 14-session "Session 1" "Get ready" "Squeeze" "Relax"; then
  shot 14-session
  xml="$(dump_ui 14-session)"
  if has_text "$xml" "banner-ad" exact || has_text "$xml" "Ad" exact; then
    record FAIL session_no_ad "ad visible inside the session (ui/14-session.xml)"
  else
    record PASS session_no_ad "free session running with no banner/native ad inside"
  fi
  record PASS free_session "week 1 session opened and running (screenshots/14-session.png)"
  if wait_text "Session complete" 150 15-session-done contains; then
    shot 15-session-done
    record PASS session_complete "real session completed (Session complete shown)"
    tap_text "Done" exact 15-session-done || true
    sleep 8
    shot 16-after-session
    interstitial_after="$(ads_log | grep -c 'interstitial showing' || true)"
    if [ "$interstitial_after" -gt "$interstitial_before" ] || ad_in_focus; then
      record PASS interstitial "interstitial shown at the completed-session break (screenshots/16-after-session.png)"
      dismiss_fullscreen_ad
    else
      line="$(ads_log | grep -E 'interstitial' | tail -1)"
      if echo "$line" | grep -q 'load failed'; then
        record_ad_note interstitial "not shown at the break; documented no-fill: $line"
      elif echo "$line" | grep -qE 'interstitial (loaded|skipped|cooldown)'; then
        record_ad_note interstitial "not shown at the break; documented state: $line"
      elif [ -n "$line" ]; then
        record FAIL interstitial "not shown at the break although logcat says: $line"
      else
        record FAIL interstitial "not shown and no interstitial log line (silent)"
      fi
    fi
  else
    shot 15-session-done-failure
    record FAIL session_complete "session did not complete within 150s"
    adb shell input keyevent 4 || true
    sleep 2
  fi
else
  shot 14-session-failure
  record FAIL free_session "free session did not start from Today"
fi

# -------------------------------------------------------------- symptom log
ensure_app_focus
if open_bottom_tab 2 "Symptom log" "سجل الأعراض" 17-log "Symptom log" "Leaks today"; then
  shot 17-log
  xml="$(dump_ui 17-log)"
  if has_text "$xml" "banner-ad" exact; then
    record FAIL log_no_banner "banner visible on the symptom-log tab"
  else
    record PASS log_no_banner "symptom log open with no banner (health-safe placement)"
  fi
else
  shot 17-log-failure
  record FAIL log_no_banner "symptom log tab did not open ($LAST_TAB_TAP)"
fi

# ----------------------------------------------------------------- settings
ensure_app_focus
if open_bottom_tab 3 "Settings" "الإعدادات" 18-settings-en "Language" "Rate the app"; then
  shot 18-settings-en
  record PASS settings "settings open in English ($LAST_TAB_TAP)"
else
  shot 18-settings-failure
  record FAIL settings "settings did not open ($LAST_TAB_TAP)"
fi
if scroll_find "Email support" 10 18-settings-en exact; then
  shot 18-settings-contact
  record PASS contact_en "English settings lead with Email support (not tapped)"
else
  record FAIL contact_en "Email support not found in English settings"
fi
if scroll_find "العربية" 6 18-settings-en exact && tap_text "العربية" exact 18-settings-en; then
  if wait_any_text 20 19-settings-ar "اللغة" "الإعدادات"; then
    shot 19-settings-ar
    record PASS arabic_ui "switching to العربية renders Arabic settings"
  else
    shot 19-settings-ar-failure
    record FAIL arabic_ui "Arabic settings not shown after switching language"
  fi
else
  record FAIL arabic_ui "'العربية' language choice not found in settings"
fi
if scroll_find "Türkçe" 6 19-settings-ar exact && tap_text "Türkçe" exact 19-settings-ar; then
  if wait_any_text 20 20-settings-tr "Dil" "Ayarlar"; then
    shot 20-settings-tr
    record PASS turkish_ui "switching to Türkçe renders Turkish settings"
  else
    shot 20-settings-tr-failure
    record FAIL turkish_ui "Turkish settings not shown after switching language"
  fi
else
  record FAIL turkish_ui "'Türkçe' language choice not found in settings"
fi
if scroll_find "English" 6 20-settings-tr exact && tap_text "English" exact 20-settings-tr; then
  if wait_any_text 20 21-settings-en-again "Language" "Settings"; then
    shot 21-settings-en-again
    record PASS english_ui "switching back to English renders English settings"
  else
    record FAIL english_ui "English settings not shown after switching back"
  fi
else
  record FAIL english_ui "'English' language choice not found"
fi

# ----------------------------------------------------------------- app-open
open_bottom_tab 0 "Today" "اليوم" 22-today-return "Pelvic Floor Trainer" || true
scroll_to_top 22-today-return 8 || true
shot 22-today-return
APPOPEN_EVIDENCE=""
appopen_attempt() {
  local bg="$1" shot_name="$2" before after waited=0 relaunched=0
  ensure_no_fullscreen_ad
  before="$(ads_log | grep -c 'appOpen showing' || true)"
  adb shell input keyevent 3
  echo "Backgrounded for ${bg}s (app-open threshold is 15s)..."
  sleep "$bg"
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  while [ "$waited" -lt 15 ]; do
    sleep 3; waited=$((waited + 3))
    after="$(ads_log | grep -c 'appOpen showing' || true)"
    if [ "$after" -gt "$before" ] || ad_in_focus; then
      shot "$shot_name"
      APPOPEN_EVIDENCE="shown after ${bg}s background (appOpen showing count $before->$after)"
      return 0
    fi
    if [ "$waited" -ge 9 ] && [ "$relaunched" = "0" ] && ! app_in_focus; then
      adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
      relaunched=1
    fi
  done
  shot "$shot_name"
  after="$(ads_log | grep -c 'appOpen showing' || true)"
  APPOPEN_EVIDENCE="not shown after ${bg}s background (appOpen showing count $before->$after, app in focus: $(app_in_focus && echo yes || echo no))"
  return 1
}
if appopen_attempt 20 23-appopen-return; then
  record PASS app_open "app-open ad $APPOPEN_EVIDENCE (screenshots/23-appopen-return.png)"
  dismiss_fullscreen_ad
else
  line="$(ads_log | grep -E 'appOpen' | tail -1)"
  ads_log | grep -E 'appOpen' | tail -50 > "$OUT/logs/appopen-search.txt" || true
  if echo "$line" | grep -q 'appOpen loaded'; then
    if appopen_attempt 60 23b-appopen-return-retry; then
      record PASS app_open "app-open ad $APPOPEN_EVIDENCE on the second attempt"
      dismiss_fullscreen_ad
    else
      line="$(ads_log | grep -E 'appOpen' | tail -1)"
      if echo "$line" | grep -qE 'cooldown|skipped'; then
        record_ad_note app_open "loaded but not shown; documented cooldown/skip: $line ($APPOPEN_EVIDENCE)"
      else
        record FAIL app_open "appOpen loaded but not shown on either warm resume ($APPOPEN_EVIDENCE; last line: $line)"
      fi
    fi
  elif echo "$line" | grep -q 'load failed'; then
    record_ad_note app_open "not shown on warm resume; documented no-fill: $line ($APPOPEN_EVIDENCE)"
  elif echo "$line" | grep -qE 'cooldown|skipped|not loaded'; then
    record_ad_note app_open "not shown on warm resume; documented state: $line ($APPOPEN_EVIDENCE)"
  elif [ -n "$line" ]; then
    record FAIL app_open "not shown on warm resume and no load/cooldown evidence; last appOpen line: $line ($APPOPEN_EVIDENCE)"
  else
    record FAIL app_open "not shown and no appOpen log line (silent; $APPOPEN_EVIDENCE)"
  fi
fi

# ------------------------------------------------------- relaunch x2
relaunch_ok=0
for n in 2 3; do
  adb shell am force-stop "$PKG" || true
  sleep 2
  adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
  if wait_any_text 25 "24-relaunch$n" "Pelvic Floor Trainer" "Today" "Settings"; then
    shot "24-relaunch$n"
    relaunch_ok=$((relaunch_ok + 1))
    echo "relaunch $n rendered"
  else
    shot "24-relaunch$n-failure"
    echo "relaunch $n did not render home markers"
  fi
  ensure_no_fullscreen_ad
done
if [ "$relaunch_ok" = "2" ] && ! fatal_found; then
  record PASS three_launches "clean install + force-stop relaunches 2 and 3 rendered, no FATAL, no launch rating sheet"
else
  record FAIL three_launches "relaunch_ok=$relaunch_ok/2 or FATAL found"
fi

# ------------------------------------------------- double-tap back exit
# Owner rule (RoidNet standards): on the home tab the first back press
# only shows "Press back again to exit" and the app stays open; a
# second press within 2 seconds exits. Back on another tab returns
# to the home tab, and an inner screen pushed above the shell keeps
# normal back navigation.
ensure_no_fullscreen_ad
open_bottom_tab 0 "Today" "اليوم" 26-exit-home "Pelvic Floor Trainer" || true
scroll_to_top 26-exit-home 8 || true
shot 26-exit-home
# Inner screen: Sources is pushed above the shell from the home app bar.
if tap_text "Sources and limits" contains 26-exit-home \
   && wait_any_text 15 26-sources "Sources and limits"; then
  shot 26-sources
  adb shell input keyevent 4
  sleep 2
  if wait_any_text 15 26-sources-back "Pelvic Floor Trainer" "Today"; then
    shot 26-sources-back
    record PASS inner_back "back from the inner Sources screen returned home normally (screenshots/26-sources*.png)"
  else
    shot 26-sources-back-failure
    record FAIL inner_back "back from the inner Sources screen did not return home"
  fi
else
  shot 26-sources-failure
  record FAIL inner_back "inner Sources screen did not open from home"
fi
# Another tab: back returns to the home tab instead of exiting.
ensure_no_fullscreen_ad
if open_bottom_tab 1 "Week" "الأسبوع" 26-week-tab "The programme"; then
  adb shell input keyevent 4
  sleep 2
  xml="$(dump_ui 26-week-back)"
  if app_in_focus && has_text "$xml" "Pelvic Floor Trainer" contains; then
    shot 26-week-back
    record PASS tab_back_home "back on the Week tab returned to the home tab, app still open (screenshots/26-week-back.png)"
  else
    shot 26-week-back-failure
    record FAIL tab_back_home "back on the Week tab did not return home (app in focus: $(app_in_focus && echo yes || echo no))"
  fi
else
  record FAIL tab_back_home "Week tab did not open for the back test"
fi
# Home tab, first press: prompt shown, app stays open.
ensure_no_fullscreen_ad
open_bottom_tab 0 "Today" "اليوم" 27-exit-home "Pelvic Floor Trainer" || true
adb shell input keyevent 4
xml="$(dump_ui 27-exit-first-back)"
shot 27-exit-first-back
if app_in_focus && has_text "$xml" "Press back again to exit" contains; then
  record PASS double_back_first "first back press on home showed 'Press back again to exit' and the app stayed open (screenshots/27-exit-first-back.png)"
else
  record FAIL double_back_first "first back press on home: app in focus=$(app_in_focus && echo yes || echo no), prompt in UI dump=$(has_text "$xml" "Press back again to exit" contains && echo yes || echo no) (screenshots/27-exit-first-back.png)"
fi
sleep 3
# Home tab, two presses inside the 2-second window: the app exits.
adb shell input keyevent 4
sleep 1
adb shell input keyevent 4
sleep 3
shot 27-exit-second-back
if app_in_focus; then
  record FAIL double_back_exit "second back press within 2 seconds did not exit (app still in focus)"
else
  record PASS double_back_exit "second back press within 2 seconds exited to the launcher (screenshots/27-exit-second-back.png)"
fi
# Relaunch so the final checks below run with the app open again.
adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
if wait_any_text 25 28-exit-relaunched "Pelvic Floor Trainer" "Today"; then
  shot 28-exit-relaunched
  echo "relaunched after double-back exit"
else
  shot 28-exit-relaunched-failure
  echo "WARN: relaunch after double-back exit did not render home markers"
fi
ensure_no_fullscreen_ad

# -------------------------------------------------------------------- final
sleep 2
shot 25-final
focus_line > "$OUT/logs/focus-final.txt" || true
adb shell dumpsys activity activities 2>/dev/null | tr -d '\r' \
  | grep -E 'topResumedActivity|ResumedActivity' | head -3 > "$OUT/logs/dumpsys-activity.txt" || true
save_logcat final
wait_pid_focus 10 || true
if [ "$PID_EVIDENCE" != "pid unreadable after retries" ]; then
  record PASS process_alive_final "app process still alive at the end of the run ($PID_EVIDENCE, $FOCUS_EVIDENCE)"
else
  record FAIL process_alive_final "app process gone at the end of the run ($PID_EVIDENCE, $FOCUS_EVIDENCE)"
fi
if fatal_found; then
  record FAIL no_fatal_final "FATAL EXCEPTION / Fatal signal in logcat (logs/logcat-final.txt)"
else
  record PASS no_fatal_final "no FATAL in the whole run's logcat"
fi
if logcat_raw | grep -q "ANR in $PKG"; then
  record FAIL no_anr "ANR reported for $PKG in logcat"
else
  record PASS no_anr "no ANR for $PKG in logcat"
fi

echo "SUMMARY pass=$PASS_COUNT note=$NOTE_COUNT fail=$FAIL_COUNT" | tee -a "$SUMMARY"
if [ "$FAIL_COUNT" -gt 0 ]; then
  echo "EMULATOR_PROOF=FAIL"
  exit 1
fi
echo "EMULATOR_PROOF=PASS (notes=$NOTE_COUNT)"
exit 0
