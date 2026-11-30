#!/usr/bin/env bash
# Overnight paced QA loop — rate-limit-safe (3 journeys per ~16-min window).
# Run under caffeinate so the Mac stays awake. Logs every run; keeps failure
# screenshots + a baseline set for morning review.
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home}"
export PATH="/opt/homebrew/opt/openjdk/bin:$HOME/.maestro/bin:$PATH"
export MAESTRO_CLI_NO_ANALYTICS=1
UDID="${SIM_UDID:-F1ABC4E3-0A51-4116-A4E7-9C9A8BCBF004}"
APP="social.nox"
cd "$(dirname "$0")/.."    # expo/

STAMP=$(date +%Y%m%d-%H%M%S)
BASE="/private/tmp/claude-501/-Users-rayan/9e7fec0c-c149-4e5e-83ed-e241176905c0/scratchpad/overnight-$STAMP"
mkdir -p "$BASE/baseline" "$BASE/failures"
LOG="$BASE/overnight-qa.log"
JOURNEYS=(.maestro/journeys/*.yaml)
N=${#JOURNEYS[@]}
END=$(( $(date +%s) + 8*3600 ))     # run ~8 hours
idx=0; cycle=0

echo "overnight QA started $(date) — $N journeys, 8h, 3/cycle, 16-min windows" | tee "$LOG"

while [ "$(date +%s)" -lt "$END" ]; do
  cycle=$((cycle+1))
  echo "" >> "$LOG"; echo "=== cycle $cycle — $(date '+%H:%M:%S') ===" >> "$LOG"
  # keep the sim alive
  xcrun simctl list devices 2>/dev/null | grep "$UDID" | grep -q Booted || xcrun simctl boot "$UDID" 2>/dev/null
  for k in 0 1 2; do
    J="${JOURNEYS[$(( (idx+k) % N ))]}"
    name=$(basename "$J" .yaml)
    xcrun simctl location "$UDID" set 38.9897,-76.9378 2>/dev/null
    xcrun simctl terminate "$UDID" "$APP" 2>/dev/null; sleep 2
    out=$(maestro test "$J" 2>&1)
    fails=$(echo "$out" | grep -c "FAILED")
    tdir=$(ls -dt "$HOME/.maestro/tests"/*/"$name" 2>/dev/null | head -1)
    if [ "$fails" -gt 0 ]; then
      step=$(echo "$out" | grep "FAILED" | head -1 | sed 's/^ *//;s/\.\.\. FAILED.*//')
      echo "  c$cycle $name: FAIL — $step" >> "$LOG"
      # preserve failure screenshots
      fd="$BASE/failures/c${cycle}-${name}"; mkdir -p "$fd"
      [ -n "$tdir" ] && cp "$tdir/takeScreenshot/"*.png "$fd/" 2>/dev/null
      last=$(ls -t "$tdir/screenshots/"*.png 2>/dev/null | head -1)
      [ -n "$last" ] && cp "$last" "$fd/zz-final.png" 2>/dev/null
    else
      echo "  c$cycle $name: pass" >> "$LOG"
    fi
    # baseline: keep named screenshots from the first cycle only
    if [ "$cycle" -eq 1 ] && [ -n "$tdir" ]; then
      for f in "$tdir/takeScreenshot/"*.png; do [ -f "$f" ] && cp "$f" "$BASE/baseline/${name}--$(basename "$f")"; done
    fi
  done
  idx=$(( (idx+3) % N ))
  # rate-limit window: 16 min between batches (3 journeys ≈ 25 req << 100/15min)
  [ "$(date +%s)" -lt "$END" ] && sleep 960
done
echo "" >> "$LOG"; echo "overnight QA finished $(date) — $cycle cycles" >> "$LOG"
# summary
echo "=== FAILURES ===" >> "$LOG"
grep "FAIL" "$LOG" | sort | uniq -c | sort -rn >> "$LOG" 2>/dev/null
echo "DONE. Log: $LOG"
