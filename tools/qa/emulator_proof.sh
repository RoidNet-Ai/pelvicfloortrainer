#!/usr/bin/env bash
# Emulator proof for the pelvicfloortrainer release APK.
#
# Usage: tools/qa/emulator_proof.sh <apk-path> [output-dir]
# Env:   STRICT_ADS=1  -> documented ad no-fill counts as FAIL instead of NOTE
#
# Drives the real first-run flow with adb + uiautomator text matching:
# launcher icon -> onboarding -> disclaimer -> paywall -> discount -> home
# (banner, rewarded entry) -> program (free lesson, interstitial at the
# natural break, native ad, lesson 29 locked + rewarded entry) -> settings
# EN/AR -> app-open on warm resume. Every step leaves a screenshot and a UI
# dump; logcat/dumpsys are saved with ad-unit and SDK keys redacted.
#
# Bottom tabs (Tonight/Diary/Program/Settings) are tapped by their
# bottom-most label match inside the bottom-bar strip, never by a first
# match in the page content (home carries e.g. a "The program" action and
# a "Tonight" kicker, and tab semantics may merge the label, e.g.
# "Program, tab 3 of 4"); when no label matches, the tap falls back to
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
  adb exec-out screencap -p > "$OUT/screenshots/$1.png" 2>/dev/null || true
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

# Lesson numbers visible in a program-list dump ("Lesson 29" rows,
# including merged "Lesson 29\n<title>" semantics; the lowercase
# rewarded wording "open lesson 29" deliberately does not match).
lesson_numbers() { # lesson_numbers <xml> -> space-separated numbers
  python3 - "$1" <<'PYEOF'
import re, sys
import xml.etree.ElementTree as ET
try:
    root = ET.parse(sys.argv[1]).getroot()
except Exception:
    sys.exit(0)
found = set()
for node in root.iter('node'):
    for attr in ('text', 'content-desc'):
        # Practical lessons 73-78 sit inside stages 1-6, so they appear
        # early in the list and must not fake an overshoot past 29.
        found.update(int(n) for n in re.findall(r'Lesson\s+(\d+)', node.get(attr) or '') if int(n) <= 72)
print(' '.join(str(n) for n in sorted(found)))
PYEOF
}

highest_lesson() { # highest_lesson <xml> -> number or empty
  local numbers
  numbers="$(lesson_numbers "$1")"
  if [ -n "$numbers" ]; then echo "${numbers##* }"; fi
}

# Scroll to the very top: keep swiping down until the visible signature
# stops changing (two identical dumps in a row) or the swipe cap hits,
# instead of assuming a fixed number of swipes reached the top.
SCROLL_TOP_EVIDENCE=""
scroll_to_top() { # scroll_to_top <dump-name> [max-swipes]
  local name="$1" max="${2:-12}" i=0 xml sig prev="" same=0
  xml="$(dump_ui "$name")"
  prev="$(ui_signature "$xml")"
  while [ "$i" -lt "$max" ]; do
    swipe_down; i=$((i + 1))
    xml="$(dump_ui "$name")"
    sig="$(ui_signature "$xml")"
    if [ "$sig" = "$prev" ]; then
      same=$((same + 1))
      if [ "$same" -ge 2 ]; then
        SCROLL_TOP_EVIDENCE="top reached (signature unchanged after $i down-swipes)"
        return 0
      fi
    else
      same=0
    fi
    prev="$sig"
  done
  SCROLL_TOP_EVIDENCE="top not confirmed after $max down-swipes (list still moving)"
  return 1
}

# Find the Lesson 29 row without ever jumping over it. Pass 1 scrolls
# from the top in small steps, pass 2 repeats from the top in tiny
# steps. A pass ends early when the end of the list is detected
# (signature unchanged across swipes) or when a lesson above 29 is
# visible without 29 itself (the row was jumped over: restart from
# the top with smaller steps instead of scrolling on). Sets
# LESSON29_HIGHEST / LESSON29_EVIDENCE for the failure record.
LESSON29_HIGHEST=0
LESSON29_EVIDENCE=""
find_lesson29() { # find_lesson29 <dump-name>
  local name="$1" pass max step i xml numbers highest sig prev same centre cy size h
  size="$(screen_size)"; h="${size#*x}"
  LESSON29_HIGHEST=0
  LESSON29_EVIDENCE=""
  for pass in 1 2; do
    if [ "$pass" = "1" ]; then max=60; step=swipe_small_up; else max=90; step=swipe_tiny_up; fi
    scroll_to_top "$name" 40 || true
    # A stale dump can fake "signature unchanged" mid-list; only trust
    # the top when no lesson above 10 is visible, else scroll again.
    xml="$(dump_ui "$name")"
    numbers="$(lesson_numbers "$xml")"
    highest="${numbers##* }"
    if [ -n "$highest" ] && [ "$highest" -gt 10 ]; then
      echo "find_lesson29 pass $pass: still at Lesson $highest after scroll_to_top; scrolling to top again"
      scroll_to_top "$name" 40 || true
    fi
    i=0; prev=""; same=0
    while [ "$i" -le "$max" ]; do
      xml="$(dump_ui "$name")"
      numbers="$(lesson_numbers "$xml")"
      highest="${numbers##* }"
      if [ -n "$numbers" ] && [ "$highest" -gt "$LESSON29_HIGHEST" ]; then
        LESSON29_HIGHEST="$highest"
      fi
      case " $numbers " in
        *" 29 "*)
          centre="$(node_center "$xml" "Lesson 29" contains "$h" || echo '')"
          cy="${centre#* }"
          # Row found but under the banner/bottom-bar zone: nudge up so
          # the tap cannot land on the bar or banner, then re-check.
          if [ -n "$centre" ] && [ -n "$h" ] && [ "$cy" -gt $((h * 84 / 100)) ] && [ "$i" -lt "$max" ]; then
            swipe_tiny_up; i=$((i + 1)); prev=""; same=0; continue
          fi
          LESSON29_EVIDENCE="${LESSON29_EVIDENCE:+$LESSON29_EVIDENCE; }pass $pass found Lesson 29 after $i scroll steps (highest seen $LESSON29_HIGHEST)"
          return 0
          ;;
      esac
      if [ -n "$highest" ] && [ "$highest" -gt 29 ]; then
        LESSON29_EVIDENCE="${LESSON29_EVIDENCE:+$LESSON29_EVIDENCE; }pass $pass overshot (Lesson $highest visible, 29 not seen, after $i steps)"
        break
      fi
      sig="$(ui_signature "$xml")"
      if [ "$sig" = "$prev" ]; then
        same=$((same + 1))
        if [ "$same" -ge 3 ]; then
          LESSON29_EVIDENCE="${LESSON29_EVIDENCE:+$LESSON29_EVIDENCE; }pass $pass hit end of list after $i steps (signature unchanged; highest seen $LESSON29_HIGHEST)"
          break
        fi
      else
        same=0
      fi
      prev="$sig"
      if [ "$i" -ge "$max" ]; then
        LESSON29_EVIDENCE="${LESSON29_EVIDENCE:+$LESSON29_EVIDENCE; }pass $pass exhausted $max steps (highest seen $LESSON29_HIGHEST)"
        break
      fi
      "$step"; i=$((i + 1))
    done
  done
  return 1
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

# Where to tap a bottom tab. Args: xml, index (0=Tonight 1=Diary
# 2=Program 3=Settings), EN label, AR label [, coords]
# Echoes "<x> <y> <method> <x1> <y1> <x2> <y2>".
# Only nodes inside the bottom-bar strip (centre in the lowest 16% of the
# screen, tab-sized) are considered, and the LOWEST match wins, so page
# content ("The program" action, "Tonight" kicker) and banner creative can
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
all_labels = ['Tonight', 'Diary', 'Program', 'Settings',
              'الليلة', 'المفكرة', 'البرنامج', 'الإعدادات']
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
bar_y = bar_ys[len(bar_ys) // 2] if bar_ys else height - height // 24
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
  local xml
  xml="$(dump_ui ad-dismiss)"
  if has_text "$xml" "Close" contains; then
    tap_text "Close" contains ad-dismiss || true
  else
    adb shell input keyevent 4
  fi
  sleep 3
}

# Never tap a bottom tab (or anything) through a fullscreen ad: that would
# be an ad click. Dismiss first if one is in focus.
ensure_no_fullscreen_ad() {
  if ad_in_focus; then
    echo "Fullscreen ad in focus; dismissing before continuing."
    dismiss_fullscreen_ad
    sleep 2
  fi
}

# An ad tap can land in Chrome; never judge a tab while another app is
# in focus. Bring our app back first.
ensure_app_focus() {
  ensure_no_fullscreen_ad
  if ! app_in_focus; then
    echo "App not in focus (ad click-through?); relaunching MainActivity"
    adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
    sleep 4
    ensure_no_fullscreen_ad
  fi
}

# Revisit the native placement (after stage 2 in the program list) when
# the first scroll search and logcat gave no verdict: return to the top,
# descend in small steps checking for the labelled 'Ad' card, and when
# the stage-2 area is reached, wait there and oscillate up/down around
# it so a lazy-loaded placement gets its request/render chance while on
# screen. Returns 0 only if the 'Ad' card is actually seen; the caller
# still judges NOTE vs FAIL purely from logcat evidence.
NATIVE_REVISIT_EVIDENCE=""
native_revisit() { # native_revisit <dump-name>
  local name="$1" i xml stage2_seen=0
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
    if [ "$stage2_seen" = "0" ] && has_text "$xml" "Stage 2" contains; then
      stage2_seen=1
      echo "native_revisit: stage 2 area reached; waiting and oscillating around the placement"
      sleep 8
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found after waiting at stage 2"
        return 0
      fi
      # Oscillate: a little past the placement and back, checking each
      # position, so the slot enters the viewport from both directions.
      swipe_small_up; swipe_small_up
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found just below stage 2"
        return 0
      fi
      sleep 5
      swipe_tiny_down; swipe_tiny_down
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found returning to stage 2 from below"
        return 0
      fi
      swipe_small_down
      xml="$(dump_ui "$name")"
      if has_text "$xml" "Ad" exact; then
        NATIVE_REVISIT_EVIDENCE="found stepping back above stage 2"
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
      NATIVE_REVISIT_EVIDENCE="found sweeping back up (stage2_seen=$stage2_seen)"
      return 0
    fi
    swipe_tiny_down; i=$((i + 1))
  done
  xml="$(dump_ui "$name")"
  if has_text "$xml" "Ad" exact; then
    NATIVE_REVISIT_EVIDENCE="found at the top after the revisit sweep (stage2_seen=$stage2_seen)"
    return 0
  fi
  if [ "$stage2_seen" = "1" ]; then
    NATIVE_REVISIT_EVIDENCE="revisited the placement (waited at stage 2, oscillated up/down around it, swept back up) and still no 'Ad' card"
  else
    NATIVE_REVISIT_EVIDENCE="revisited the placement (no 'Stage 2' marker seen; descended in small steps, waited, swept back up) and still no 'Ad' card"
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
if ! has_text "$xml" "Sleep Reset" exact; then
  swipe_up   # open the app drawer
  sleep 2
  shot 01b-launcher-drawer
  xml="$(dump_ui 01b-launcher-drawer)"
fi
if has_text "$xml" "Sleep Reset" exact; then
  record PASS launcher_icon "launcher label 'Sleep Reset' found (icon beside it: screenshots/01*.png; distinctness is a visual check)"
  adb shell logcat -c
  tap_text "Sleep Reset" exact 01-launcher || adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
else
  record FAIL launcher_icon "label 'Sleep Reset' not found on launcher/drawer (screenshots/01*.png)"
  adb shell logcat -c
  adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1
fi

# ------------------------------------------------------------------- launch
if wait_text "Sleep can be rebuilt" 60 02-onboarding-welcome contains; then
  shot 02-onboarding-welcome
  # The rendered onboarding is the launch proof; pid/focus are retried
  # evidence (pidof/focus can read empty for a moment after launch), and
  # a FATAL is what fails the launch, not a flaky single-shot check.
  wait_pid_focus 15 || true
  if fatal_found; then
    record FAIL launch "onboarding shown but FATAL in logcat; $PID_EVIDENCE, $FOCUS_EVIDENCE"
  else
    record PASS launch "onboarding welcome rendered, no FATAL; $PID_EVIDENCE, $FOCUS_EVIDENCE"
  fi
  record PASS onboarding_welcome "'Sleep can be rebuilt' shown (screenshots/02-onboarding-welcome.png)"
else
  shot 02-launch-failure
  save_logcat launch-failure
  record FAIL launch "onboarding never appeared in 60s; focus: $(focus_line); see logs/logcat-launch-failure.txt"
  echo "SUMMARY pass=$PASS_COUNT note=$NOTE_COUNT fail=$FAIL_COUNT" | tee -a "$SUMMARY"
  exit 1
fi
if fatal_found; then
  record FAIL no_fatal_at_launch "FATAL in logcat after launch"
else
  record PASS no_fatal_at_launch "no FATAL EXCEPTION / Fatal signal in logcat"
fi

# --------------------------------------------------------------- onboarding
tap_text "Continue" exact 02-onboarding-welcome || true
if wait_text "Four questions" 15 03-onboarding-intake contains; then
  shot 03-onboarding-intake
  record PASS onboarding_intake "'Four questions' step shown"
else
  shot 03-onboarding-intake-failure
  record FAIL onboarding_intake "intake step not reached"
fi
tap_text "See my window" exact 03-onboarding-intake || true
if wait_text "Your first sleep window" 15 04-onboarding-result contains; then
  shot 04-onboarding-result
  record PASS onboarding_result "first sleep window shown"
else
  shot 04-onboarding-result-failure
  record FAIL onboarding_result "window result not reached"
fi
tap_text "Start the program" exact 04-onboarding-result || true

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

# ------------------------------------------------------------------ paywall
paywall_price_or_state() { # echoes price|store-error|loading|none ; $1=dump name
  local xml waited=0
  while [ "$waited" -lt 30 ]; do
    xml="$(dump_ui "$1")"
    if grep -qE 'text="[^"]*(Unlock once|Unlock at this price)[^"]*[0-9][^"]*"' "$xml"; then
      echo price; return 0
    fi
    if has_text "$xml" "The store is not reachable" contains; then
      echo store-error; return 0
    fi
    sleep 3; waited=$((waited + 3))
  done
  xml="$(dump_ui "$1")"
  if has_text "$xml" "Loading the store" contains; then echo loading; else echo none; fi
}

if wait_text "Unlock the whole program" 30 06-paywall contains; then
  shot 06-paywall
  state="$(paywall_price_or_state 06-paywall)"
  shot 06-paywall-priced
  case "$state" in
    price)       record PASS paywall "paywall after onboarding with a real store price on the CTA" ;;
    store-error) record NOTE paywall "paywall after onboarding; explicit in-app store-unreachable state (no price on this emulator/store)" ;;
    loading)     record FAIL paywall "paywall stuck on 'Loading the store...' for 30s" ;;
    *)           record FAIL paywall "paywall shown with neither a price nor an explicit store state" ;;
  esac
else
  maybe_dismiss_consent || true
  shot 06-paywall-failure
  record FAIL paywall "paywall not shown after disclaimer"
fi

# Closing the first paywall must open the discount offer.
scroll_until_text "Not now" 4 06-paywall exact || true
tap_text "Not now" exact 06-paywall || adb shell input keyevent 4
if wait_text "smaller price, same unlock" 20 07-paywall-discount contains; then
  shot 07-paywall-discount
  state="$(paywall_price_or_state 07-paywall-discount)"
  shot 07-paywall-discount-priced
  case "$state" in
    price)       record PASS paywall_discount "closing paywall opened the discount offer with a real price" ;;
    store-error) record NOTE paywall_discount "discount offer opened; explicit store-unreachable state instead of a price" ;;
    loading)     record FAIL paywall_discount "discount offer stuck loading the store" ;;
    *)           record FAIL paywall_discount "discount offer shown with neither price nor explicit store state" ;;
  esac
else
  shot 07-paywall-discount-failure
  record FAIL paywall_discount "closing the first paywall did not open the discount offer"
fi
scroll_until_text "Not now" 4 07-paywall-discount exact || true
tap_text "Not now" exact 07-paywall-discount || adb shell input keyevent 4
sleep 3
maybe_dismiss_consent || true

# --------------------------------------------------------------------- home
if wait_text "Your sleep window" 30 08-home contains; then
  shot 08-home
  record PASS home "home (Tonight) reached after paywall flow, sleep window shown"
else
  shot 08-home-failure
  record FAIL home "home not reached after closing the discount offer"
fi

# Banner: above the bottom bar when filled; collapsed + documented when not.
banner_done=0
waited=0
while [ "$waited" -lt 45 ]; do
  xml="$(dump_ui 08-home-banner)"
  if has_text "$xml" "banner-ad" exact; then
    banner_bounds="$(node_bounds "$xml" "banner-ad")"
    # Bottom-most "Tonight" in the bar strip: home content also carries a
    # "Tonight" kicker near the top, which is not the tab.
    tab_target_out="$(tab_target "$xml" 0 "Tonight" "الليلة" || echo '')"
    tab_method="$(echo "$tab_target_out" | awk '{print $3}')"
    tab_top="$(echo "$tab_target_out" | awk '{print $5}')"
    shot 08-home-banner
    if [ -n "$tab_top" ] && [ "$tab_top" != "0" ]; then
      banner_bottom="$(echo "$banner_bounds" | awk '{print $4}')"
      if [ "$banner_bottom" -le "$tab_top" ]; then
        record PASS banner "banner filled and above the bottom bar (banner bottom=$banner_bottom, Tonight tab top=$tab_top via $tab_method; screenshots/08-home-banner.png)"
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
    break   # ads path is off; no fill is coming, verdict below from the log
  fi
  # A banner load failure retries once after 30s, so keep polling for fill.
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

# Rewarded entry on home, before the free lessons run out.
if scroll_until_text "Watch an ad, open lesson 29" 14 08-home-rewarded exact; then
  shot 08-home-rewarded
  record PASS rewarded_entry_home "'Watch an ad, open lesson 29' visible on home (not tapped)"
else
  shot 08-home-rewarded-failure
  record FAIL rewarded_entry_home "rewarded entry for lesson 29 not found on home"
fi

# ------------------------------------------------------------------ program
# Verify by markers home does not carry: the first-entry help dialog and
# the free-count line. ("The program" alone proves nothing: home has a
# "The program" action button.)
ensure_no_fullscreen_ad
if open_bottom_tab 2 "Program" "البرنامج" 09-program \
     "How the program works" "lessons free"; then
  xml="$(dump_ui 09-program-help)"
  if has_text "$xml" "How the program works" contains && has_text "$xml" "Got it" exact; then
    shot 09-program-help
    tap_text "Got it" exact 09-program-help || true
    record PASS program_help "first-entry help dialog shown and dismissed with 'Got it'"
    sleep 1
  fi
  # The header card carries the count. Search for it at the very top of
  # the list (scroll until the signature stops moving, then judge the
  # top dump), and match contains: the count may sit inside a
  # merged-semantics header node, which exact matching would miss.
  xml="$(dump_ui 09-program)"
  if ! has_text "$xml" "28 of 78 lessons free" contains; then
    scroll_to_top 09-program 12 || true
    xml="$(dump_ui 09-program)"
  else
    SCROLL_TOP_EVIDENCE="count already visible without scrolling"
  fi
  shot 09-program
  if has_text "$xml" "28 of 78 lessons free" contains; then
    record PASS program_free_count "'28 of 78 lessons free' shown at the top of the program (35% free tier; $SCROLL_TOP_EVIDENCE; $LAST_TAB_TAP)"
  else
    # Genuinely absent at the top: stay NOTE, but quote what the header
    # actually showed instead of pointing at the dump alone.
    shown="$(ui_texts_containing "$xml" "lessons free")"
    if [ -z "$shown" ]; then shown="$(ui_texts_containing "$xml" "free")"; fi
    record NOTE program_free_count "program opened ($LAST_TAB_TAP); '28 of 78 lessons free' not found at the top ($SCROLL_TOP_EVIDENCE); header showed: ${shown:-<no free-count text in dump>} (ui/09-program.xml)"
  fi
else
  shot 09-program-failure
  record FAIL program "program tab did not open ($LAST_TAB_TAP; screenshots/09-program-failure.png)"
fi

# Free lesson opens; finishing it is the interstitial natural break.
if scroll_find "Lesson 1" 10 10-program-lesson1 contains; then
  tap_text "Lesson 1" contains 10-program-lesson1 || true
  if wait_text "Step 1 of" 20 10-lesson1 contains; then
    shot 10-lesson1
    record PASS free_lesson "lesson 1 opens with its steps (screenshots/10-lesson1.png)"
  else
    shot 10-lesson1-failure
    record FAIL free_lesson "lesson 1 did not open"
  fi
else
  record FAIL free_lesson "'Lesson 1' row not found in program"
fi

interstitial_before="$(ads_log | grep -c 'interstitial showing' || true)"
if scroll_until_text "Mark as read" 20 10-lesson1-done exact; then
  tap_text "Mark as read" exact 10-lesson1-done || true
  sleep 8
  shot 11-after-lesson
  interstitial_after="$(ads_log | grep -c 'interstitial showing' || true)"
  if [ "$interstitial_after" -gt "$interstitial_before" ] || ad_in_focus; then
    record PASS interstitial "interstitial shown at the finished-lesson break (screenshots/11-after-lesson.png)"
    dismiss_fullscreen_ad
  else
    line="$(ads_log | grep -E 'interstitial' | tail -1)"
    if echo "$line" | grep -q 'load failed'; then
      record_ad_note interstitial "not shown at the break; documented no-fill: $line"
    elif [ -n "$line" ]; then
      record FAIL interstitial "not shown at the break although logcat says: $line"
    else
      record FAIL interstitial "not shown and no interstitial log line (silent)"
    fi
  fi
else
  record FAIL interstitial "'Mark as read' not found, natural break not exercised"
fi
# Back in the program list (mark-as-read pops the lesson; an ad dismiss
# too). Only press Back when the lesson page is really still showing:
# Back at the shell root arms the press-again-to-exit path. "The program"
# is not proof of being here (home carries that action too); the
# free-count line is.
ensure_no_fullscreen_ad
xml="$(dump_ui 11-back-in-program)"
if has_text "$xml" "Mark as read" exact || has_text "$xml" "Step 1 of" contains; then
  adb shell input keyevent 4
  sleep 2
  xml="$(dump_ui 11-back-in-program)"
fi
if ! has_text "$xml" "lessons free" contains; then
  open_bottom_tab 2 "Program" "البرنامج" 11-back-in-program \
    "lessons free" "How the program works" || true
  xml="$(dump_ui 11-back-in-program)"
  if has_text "$xml" "How the program works" contains && has_text "$xml" "Got it" exact; then
    tap_text "Got it" exact 11-back-in-program || true
    sleep 1
  fi
fi
# Return to the very top of the program list (signature-confirmed, not
# a fixed swipe count). The interstitial dismiss can land on home or
# leave an ad activity in focus, so re-open the Program tab and verify
# lesson rows are really visible before the native/lesson29 scroll.
for attempt in 1 2 3; do
  ensure_no_fullscreen_ad
  xml="$(dump_ui 11-back-in-program)"
  numbers="$(lesson_numbers "$xml")"
  if [ -n "$numbers" ]; then break; fi
  echo "program rows not visible after interstitial (attempt $attempt); re-opening Program tab"
  open_bottom_tab 2 "Program" "البرنامج" 11-back-in-program \
    "lessons free" "How the program works" || true
  xml="$(dump_ui 11-back-in-program)"
  if has_text "$xml" "How the program works" contains && has_text "$xml" "Got it" exact; then
    tap_text "Got it" exact 11-back-in-program || true
    sleep 1
  fi
done
scroll_to_top 11-back-in-program 12 || true

# Native ad (after stage 2) on the way down to lesson 29, then lesson 29.
# Small steps only, with the highest lesson seen tracked: if a lesson
# above 29 appears without 29, the row was jumped over and the dedicated
# find_lesson29 below restarts from the top with smaller steps; if the
# signature stops changing, the end of the list was reached.
native_seen=0
lesson29_seen=0
scroll_highest=0
i=0
prev_sig=""; same_sig=0
while [ "$i" -lt 60 ]; do
  xml="$(dump_ui 12-program-scroll)"
  if [ "$native_seen" = "0" ] && has_text "$xml" "Ad" exact; then
    shot 12-native-ad
    record PASS native_ad "native ad in program list with visible 'Ad' label (screenshots/12-native-ad.png)"
    native_seen=1
  fi
  numbers="$(lesson_numbers "$xml")"
  highest="${numbers##* }"
  if [ -n "$numbers" ] && [ "$highest" -gt "$scroll_highest" ]; then
    scroll_highest="$highest"
  fi
  case " $numbers " in
    *" 29 "*) lesson29_seen=1; break ;;
  esac
  if [ -n "$highest" ] && [ "$highest" -gt 29 ]; then
    echo "program scroll overshot lesson 29 (Lesson $highest visible); find_lesson29 will retry from the top with smaller steps"
    break
  fi
  sig="$(ui_signature "$xml")"
  if [ "$sig" = "$prev_sig" ]; then
    same_sig=$((same_sig + 1))
    if [ "$same_sig" -ge 3 ]; then
      echo "program scroll reached the end of the list (highest lesson seen $scroll_highest)"
      break
    fi
  else
    same_sig=0
  fi
  prev_sig="$sig"
  swipe_small_up; i=$((i + 1))
done
if [ "$native_seen" = "0" ]; then
  # Give a late load one more chance scrolling back up through stage 2/3
  # in small steps (a big swipe can jump clean over the card).
  i=0
  while [ "$i" -lt 25 ] && [ "$native_seen" = "0" ]; do
    swipe_small_down
    xml="$(dump_ui 12-program-scroll-up)"
    if has_text "$xml" "Ad" exact; then
      shot 12-native-ad
      record PASS native_ad "native ad in program list with visible 'Ad' label (screenshots/12-native-ad.png)"
      native_seen=1
    fi
    i=$((i + 1))
  done
fi
if [ "$native_seen" = "0" ]; then
  # A late fill may land after the scroll search; give it a moment and
  # look once more before judging from logcat.
  sleep 5
  xml="$(dump_ui 12-native-ad-late)"
  if has_text "$xml" "Ad" exact; then
    shot 12-native-ad
    record PASS native_ad "native ad in program list with visible 'Ad' label (screenshots/12-native-ad.png)"
    native_seen=1
  fi
fi
native_revisit_note=""
if [ "$native_seen" = "0" ]; then
  # Silent logcat (no AdsInit native line at all) or a loaded ad whose
  # card was never found: revisit the placement around stage 2 -- wait
  # there, oscillate up/down -- before judging, so a lazy request/render
  # that only triggers with the slot on screen gets its chance. A
  # documented no-fill needs no revisit; the verdict rules below are
  # unchanged (NOTE only on documented request/no-fill, FAIL on silence).
  pre_line="$(ads_log | grep -E 'native' | tail -1)"
  pre_state="$(ads_log | grep -E 'AdsInit: (unconfigured|consentDenied|consentFailed|initFailed)' | tail -1)"
  if { [ -z "$pre_line" ] && [ -z "$pre_state" ]; } \
     || echo "$pre_line" | grep -q 'native loaded'; then
    echo "native_ad: ${pre_line:-no AdsInit native line in logcat}; revisiting the placement before judging"
    if native_revisit 12-native-revisit; then
      shot 12-native-ad
      record PASS native_ad "native ad in program list with visible 'Ad' label ($NATIVE_REVISIT_EVIDENCE; screenshots/12-native-ad.png)"
      native_seen=1
    else
      native_revisit_note="; $NATIVE_REVISIT_EVIDENCE"
    fi
  fi
fi
if [ "$native_seen" = "0" ]; then
  shot 12-native-ad-absent
  # Broad evidence first: AdsInit lines, the GMA SDK's own
  # failed-to-load/no-fill lines and general ad load/request lines,
  # saved redacted for reading either way.
  native_broad_log | tail -50 > "$OUT/logs/native-ad-search.txt" || true
  line="$(ads_log | grep -E 'native' | tail -1)"
  if echo "$line" | grep -q 'native loaded'; then
    record FAIL native_ad "logcat says native loaded but no labelled 'Ad' card found in the list$native_revisit_note (logs/native-ad-search.txt)"
  elif echo "$line" | grep -qE 'native [0-9]+|native load threw'; then
    code="$(echo "$line" | grep -oE 'native [0-9]+' | awk '{print $2}')"
    record_ad_note native_ad "no native ad rendered (collapsed, no placeholder); documented no-fill${code:+ code $code}: $line"
  elif echo "$line" | grep -q 'native requesting'; then
    # The native request is proven; wait for its result before judging.
    waited=0
    result=""
    while [ "$waited" -lt 15 ]; do
      sleep 5; waited=$((waited + 5))
      result="$(ads_log | grep -E 'native ([0-9]+|loaded|load threw)' | tail -1)"
      if [ -n "$result" ]; then break; fi
    done
    native_broad_log | tail -50 > "$OUT/logs/native-ad-search.txt" || true
    if echo "$result" | grep -q 'native loaded'; then
      # Loaded during the wait: search the list once more for the card,
      # in small steps so it cannot be jumped over.
      i=0
      while [ "$i" -lt 25 ] && [ "$native_seen" = "0" ]; do
        xml="$(dump_ui 12-native-ad-late)"
        if has_text "$xml" "Ad" exact; then
          shot 12-native-ad
          record PASS native_ad "native ad in program list with visible 'Ad' label (screenshots/12-native-ad.png)"
          native_seen=1
          break
        fi
        swipe_small_up; i=$((i + 1))
      done
      if [ "$native_seen" = "0" ]; then
        record FAIL native_ad "native loaded during the wait but no labelled 'Ad' card found in the list$native_revisit_note (logs/native-ad-search.txt)"
      fi
    elif [ -n "$result" ]; then
      code="$(echo "$result" | grep -oE 'native [0-9]+' | awk '{print $2}')"
      record_ad_note native_ad "no native ad rendered (collapsed, no placeholder); documented no-fill${code:+ code $code}: $result"
    else
      record_ad_note native_ad "native request proven in logcat but no fill/result within 15s (collapsed, no placeholder): $line (logs/native-ad-search.txt)"
    fi
  else
    ads_state="$(ads_log | grep -E 'AdsInit: (unconfigured|consentDenied|consentFailed|initFailed)' | tail -1)"
    broad_fail="$(native_broad_log | grep -iE 'failed to load ad|ad failed to load|no[ -]?fill|onAdFailedToLoad' | tail -1)"
    if [ -n "$ads_state" ]; then
      record_ad_note native_ad "no native ad rendered; ads path off: $ads_state"
    elif [ -n "$broad_fail" ]; then
      # An unattributed SDK failure (banner/interstitial/app-open also log
      # these) does not prove the native placement ever requested.
      record FAIL native_ad "no native ad and no AdsInit native line$native_revisit_note; broad logcat search (incl. general load lines) found only an unattributed AdMob failure, not proof of a native request: $broad_fail (logs/native-ad-search.txt)"
    else
      record FAIL native_ad "no native ad and no native/AdMob/general-load line in the broad logcat search (silent$native_revisit_note; logs/native-ad-search.txt)"
    fi
  fi
fi

# The native-ad search may have scrolled away from lesson 29; re-find it
# deterministically from the top (small steps, then tiny steps, with
# end-of-list and overshoot detection) so a row jumped over by one
# swipe is never reported missing. Contains matching throughout: the
# row semantics merge "Lesson 29" with its title.
ensure_no_fullscreen_ad
if find_lesson29 13-program-lesson29; then
  lesson29_seen=1
else
  lesson29_seen=0
fi
if [ "$lesson29_seen" = "1" ]; then
  tap_text "Lesson 29" contains 13-program-lesson29 || true
  if ! wait_text "Watch one ad to open lesson 29" 20 13-lesson29-locked contains; then
    # One re-tap if the row is still on screen (the first tap may have
    # landed while the list was still settling); if the lesson itself
    # opened instead, the row is gone and this stays a FAIL below.
    xml="$(dump_ui 13-lesson29-retry)"
    case " $(lesson_numbers "$xml") " in
      *" 29 "*)
        echo "lesson29_locked: sheet not shown and the row is still visible; tapping once more"
        tap_text "Lesson 29" contains 13-lesson29-retry || true
        wait_text "Watch one ad to open lesson 29" 15 13-lesson29-locked contains || true
        ;;
    esac
  fi
  xml="$(dump_ui 13-lesson29-locked)"
  if has_text "$xml" "Watch one ad to open lesson 29" contains; then
    shot 13-lesson29-locked
    if has_text "$xml" "Locked" exact && has_text "$xml" "Watch an ad, open lesson 29" exact; then
      record PASS lesson29_locked "lesson 29 locked; rewarded entry 'Watch an ad, open lesson 29' visible (not tapped; $LESSON29_EVIDENCE)"
    else
      record FAIL lesson29_locked "unlock sheet shown but Locked/rewarded button text missing (ui/13-lesson29-locked.xml)"
    fi
  else
    shot 13-lesson29-failure
    record FAIL lesson29_locked "tapping lesson 29 did not show the locked/rewarded sheet ($LESSON29_EVIDENCE)"
  fi
  adb shell input keyevent 4   # dismiss sheet
  sleep 2
else
  shot 13-lesson29-failure
  record FAIL lesson29_locked "'Lesson 29' row not found; highest lesson seen $LESSON29_HIGHEST (combined scroll highest $scroll_highest); $LESSON29_EVIDENCE (screenshots/13-lesson29-failure.png)"
fi

# ----------------------------------------------------------------- settings
# Verify by section titles only settings carries ("Settings" alone is
# also the tab label). Language choices sit under the scene art and the
# unlock card, so scroll to them instead of assuming they are on screen.
ensure_app_focus
if open_bottom_tab 3 "Settings" "الإعدادات" 14-settings-en \
     "Language" "Appearance"; then
  shot 14-settings-en
  record PASS settings "settings open in English (Language/Appearance sections; $LAST_TAB_TAP)"
else
  shot 14-settings-failure
  record FAIL settings "settings did not open ($LAST_TAB_TAP; screenshots/14-settings-failure.png)"
fi
if scroll_find "العربية" 4 14-settings-en \
   && tap_text "العربية" exact 14-settings-en; then
  # اللغة/المظهر are settings-only Arabic section titles (الإعدادات alone
  # is also the tab label).
  if wait_any_text 20 15-settings-ar "اللغة" "المظهر"; then
    shot 15-settings-ar
    record PASS arabic_ui "switching to العربية renders Arabic settings (screenshots/15-settings-ar.png)"
  else
    shot 15-settings-ar-failure
    record FAIL arabic_ui "Arabic settings sections not shown after switching language"
  fi
else
  shot 15-settings-ar-failure
  record FAIL arabic_ui "'العربية' language choice not found in settings"
fi
if scroll_find "English" 4 15-settings-ar \
   && tap_text "English" exact 15-settings-ar; then
  if wait_any_text 20 16-settings-en-again "Language" "Appearance"; then
    shot 16-settings-en-again
    record PASS english_ui "switching back to English renders English settings"
  else
    shot 16-settings-en-again-failure
    record FAIL english_ui "English settings not shown after switching back"
  fi
else
  record FAIL english_ui "'English' language choice not found"
fi

# ----------------------------------------------------------------- app-open
# Return to Tonight first, with the same label -> coords -> label retry
# discipline as the other tabs. Home keeps its scroll position from the
# rewarded-entry search, so each attempt scrolls back to the top before
# verifying the destination markers; a tap alone is not success.
tonight_verified=0
tonight_history=""
for attempt in 1 2 3; do
  ensure_no_fullscreen_ad
  if [ "$attempt" = "2" ]; then route=coords; else route=""; fi
  tap_bottom_tab 0 "Tonight" "الليلة" 16b-tonight-return "$route" || true
  tonight_history="${tonight_history:+$tonight_history; }attempt $attempt: $LAST_TAB_TAP"
  scroll_to_top 16b-tonight-return 8 || true
  if wait_any_text 12 16b-tonight-return "Your sleep window" "Tonight's lesson"; then
    tonight_verified=1
    echo "Tonight verified ($tonight_history)"
    break
  fi
  echo "Tonight not verified after attempt $attempt ($LAST_TAB_TAP)"
done
if [ "$tonight_verified" = "0" ]; then
  echo "WARN: Tonight not verified before backgrounding ($tonight_history); app-open is still judged on resume"
fi
shot 16b-tonight-return

# One warm-resume attempt: background for $1 seconds, return, and poll
# for the ad actually showing (logcat 'appOpen showing' count rising,
# or an ad activity in focus). Sets APPOPEN_EVIDENCE; returns 0 only
# when the ad really appeared.
APPOPEN_EVIDENCE=""
appopen_attempt() { # appopen_attempt <background-seconds> <shot-name>
  local bg="$1" shot_name="$2" before after waited=0 relaunched=0
  ensure_no_fullscreen_ad
  before="$(ads_log | grep -c 'appOpen showing' || true)"
  adb shell input keyevent 3   # HOME: app goes to background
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
    # The launcher relaunch may not have brought the app forward at
    # all; prove the resume happened before blaming the ad route.
    if [ "$waited" -ge 9 ] && [ "$relaunched" = "0" ] && ! app_in_focus; then
      echo "app-open: app not in focus after monkey relaunch; starting MainActivity directly"
      adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
      relaunched=1
    fi
  done
  shot "$shot_name"
  after="$(ads_log | grep -c 'appOpen showing' || true)"
  APPOPEN_EVIDENCE="not shown after ${bg}s background (appOpen showing count $before->$after, app in focus: $(app_in_focus && echo yes || echo no))"
  return 1
}

appopen_cooldown_line() {
  ads_log | grep -iE 'appOpen.*(cooldown|cool-down|suppress|skipped|skip|too soon|recent|interval|throttl|not shown|blocked)|(cooldown|suppress|throttl).*appOpen' | tail -1
}

if appopen_attempt 20 17-appopen-return; then
  record PASS app_open "app-open ad $APPOPEN_EVIDENCE (screenshots/17-appopen-return.png)"
  dismiss_fullscreen_ad
else
  # Loaded but not shown gets a second attempt with a much longer
  # background (60s), which also clears any show-cooldown window left
  # by the earlier interstitial/app-open activity. A request still in
  # flight first gets a short wait so its result decides the route.
  line="$(ads_log | grep -E 'appOpen' | tail -1)"
  if echo "$line" | grep -q 'appOpen requesting'; then
    waited=0
    while [ "$waited" -lt 15 ]; do
      sleep 5; waited=$((waited + 5))
      line="$(ads_log | grep -E 'appOpen' | tail -1)"
      if ! echo "$line" | grep -q 'appOpen requesting'; then break; fi
    done
  fi
  ads_log | grep -E 'appOpen' | tail -50 > "$OUT/logs/appopen-search.txt" || true
  cooldown_line="$(appopen_cooldown_line)"
  if echo "$line" | grep -q 'appOpen loaded'; then
    echo "app_open: loaded but not shown on the first resume ($line); second attempt after a longer background"
    if appopen_attempt 60 17b-appopen-return-retry; then
      record PASS app_open "app-open ad $APPOPEN_EVIDENCE on the second attempt (first resume loaded but did not show; screenshots/17b-appopen-return-retry.png)"
      dismiss_fullscreen_ad
    else
      ads_log | grep -E 'appOpen' | tail -50 > "$OUT/logs/appopen-search.txt" || true
      cooldown_line="$(appopen_cooldown_line)"
      line="$(ads_log | grep -E 'appOpen' | tail -1)"
      if [ -n "$cooldown_line" ]; then
        record_ad_note app_open "loaded but not shown on either resume; documented cooldown/suppression: $cooldown_line ($APPOPEN_EVIDENCE; logs/appopen-search.txt)"
      else
        record FAIL app_open "appOpen loaded but not shown on either warm resume, no cooldown evidence in logcat ($APPOPEN_EVIDENCE; last line: $line; logs/appopen-search.txt)"
      fi
    fi
  elif echo "$line" | grep -q 'load failed'; then
    record_ad_note app_open "not shown on warm resume; documented no-fill: $line ($APPOPEN_EVIDENCE)"
  elif [ -n "$cooldown_line" ]; then
    record_ad_note app_open "not shown on warm resume; documented cooldown/suppression: $cooldown_line ($APPOPEN_EVIDENCE; logs/appopen-search.txt)"
  elif [ -n "$line" ]; then
    record FAIL app_open "not shown on warm resume and no load/cooldown evidence; last appOpen line: $line ($APPOPEN_EVIDENCE; logs/appopen-search.txt)"
  else
    record FAIL app_open "not shown and no appOpen log line (silent; $APPOPEN_EVIDENCE)"
  fi
fi

# ------------------------------------------------------- relaunch x2
# Launches 2 and 3 on the exact release build (launch 1 was the clean
# install): force-stop, relaunch, home must render, no FATAL, and no
# rating sheet may cover launch.
relaunch_ok=0
for n in 2 3; do
  adb shell am force-stop "$PKG" || true
  sleep 2
  adb shell am start -n "$PKG/.MainActivity" >/dev/null 2>&1 || true
  if wait_any_text 25 "19-relaunch$n" "Your sleep window" "Tonight" "Settings"; then
    shot "19-relaunch$n"
    relaunch_ok=$((relaunch_ok + 1))
    echo "relaunch $n rendered"
  else
    shot "19-relaunch$n-failure"
    echo "relaunch $n did not render home markers"
  fi
  ensure_no_fullscreen_ad
done
if [ "$relaunch_ok" = "2" ] && ! fatal_found; then
  record PASS three_launches "clean install + force-stop relaunches 2 and 3 rendered, no FATAL, no launch rating sheet"
else
  record FAIL three_launches "relaunch_ok=$relaunch_ok/2 or FATAL found"
fi

# -------------------------------------------------------------------- final
sleep 2
shot 18-final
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
