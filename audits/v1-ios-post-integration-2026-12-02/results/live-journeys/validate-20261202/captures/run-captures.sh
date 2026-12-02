#!/bin/bash
# Takes one of the machine's sim slots (same convention as sim.sh), runs the scratch capture tests + the timed-out live test, releases.
SD="$HOME/.cache/repmile/sim-slots"; SLOT=""
OUT="$1"; mkdir -p "$OUT"
while [ -z "$SLOT" ]; do
  for i in 1 2 3; do d="$SD/slot-$i"
    if [ -d "$d" ] && [ -f "$d/pid" ] && ! kill -0 "$(cat $d/pid)" 2>/dev/null; then rm -rf "$d"; fi
    if mkdir "$d" 2>/dev/null; then echo $$ >"$d/pid"; echo "$HOME/.codex/worktrees/myapp-v1-int-validate/MyApp · RepMile-C-4 (validate captures)" >"$d/who"; SLOT="$d"; break; fi
  done
  [ -z "$SLOT" ] && sleep 30
done
trap 'rm -rf "$SLOT"' EXIT
echo "slot: $SLOT $(date -u +%FT%TZ)"
cd "$HOME/.codex/worktrees/myapp-v1-int-validate/MyApp/ios"
xcodebuild test -project App/RepMile.xcodeproj -scheme RepMile -destination "platform=iOS Simulator,id=AB140F1F-5396-4334-8C12-C0DEE05D98D8" \
  -derivedDataPath .build/DerivedData-INT -resultBundlePath "$OUT/Captures.xcresult" -parallel-testing-enabled NO -test-timeouts-enabled YES \
  -default-test-execution-time-allowance 900 -maximum-test-execution-time-allowance 900 \
  -only-testing:RepMileUITests/ValidateCaptureTests \
  -only-testing:RepMileUITests/ValidateCaptureTests >"$OUT/test.log" 2>&1
echo "rc=$?"
grep -E "Test Case .*(passed|failed)|error:" "$OUT/test.log" | tail -12
