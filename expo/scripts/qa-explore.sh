#!/usr/bin/env bash
# QA exploration runner — drives each persona journey through the app on the
# simulator, collects every screenshot + pass/fail into a timestamped folder.
# Usage: bash scripts/qa-explore.sh   (optionally pass one journey file)
set -uo pipefail
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk/libexec/openjdk.jdk/Contents/Home}"
export PATH="/opt/homebrew/opt/openjdk/bin:$HOME/.maestro/bin:$PATH"
export MAESTRO_CLI_NO_ANALYTICS=1
UDID="${SIM_UDID:-F1ABC4E3-0A51-4116-A4E7-9C9A8BCBF004}"
APP="social.nox"

STAMP=$(date +%Y%m%d-%H%M%S)
OUT="/private/tmp/claude-501/-Users-rayan/9e7fec0c-c149-4e5e-83ed-e241176905c0/scratchpad/qa-runs/$STAMP"
mkdir -p "$OUT"
JOURNEYS=("${1:-}")
[ -z "${JOURNEYS[0]}" ] && JOURNEYS=(.maestro/journeys/*.yaml)

SUMMARY="$OUT/_summary.txt"
echo "QA run $STAMP" > "$SUMMARY"
for J in "${JOURNEYS[@]}"; do
  name=$(basename "$J" .yaml)
  echo "═══ $name ═══"
  xcrun simctl location "$UDID" set 38.9897,-76.9378 2>/dev/null
  xcrun simctl terminate "$UDID" "$APP" 2>/dev/null; sleep 2
  before=$(date +%s)
  log=$(maestro test "$J" 2>&1)
  status=$(echo "$log" | grep -cE "FAILED" )
  echo "$log" | grep -ivE "WARNING|reflect|picocli|Mutating|enable-final" | grep -E "COMPLETED|FAILED" > "$OUT/${name}.log"
  # collect screenshots: newest maestro test dir for this flow = the one just run
  tdir=$(ls -dt "$HOME/.maestro/tests"/*/"$name" 2>/dev/null | head -1)
  if [ -n "$tdir" ]; then
    for f in "$tdir/takeScreenshot/"*.png; do [ -f "$f" ] && cp "$f" "$OUT/${name}--$(basename "$f")"; done
    # also grab the LAST auto step screenshot (shows final state / failure point)
    last=$(ls -t "$tdir/screenshots/"*.png 2>/dev/null | head -1)
    [ -n "$last" ] && cp "$last" "$OUT/${name}--zz-final-$(basename "$last")"
  fi
  if [ "$status" -gt 0 ]; then
    echo "  $name: FAILED ($status step(s)) — $(echo "$log" | grep FAILED | head -1 | sed 's/^ *//')" | tee -a "$SUMMARY"
  else
    echo "  $name: PASSED" | tee -a "$SUMMARY"
  fi
done
echo ""
echo "screenshots + logs → $OUT"
ls "$OUT"/*.png 2>/dev/null | wc -l | xargs echo "total screenshots:"
echo "$OUT"
