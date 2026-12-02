#!/bin/bash
# #18: the Debug-only `-planStartToday` launch argument (`DebugPlanStart`, ios/App/Composition/Launch.swift) is absent from a Release build.
# Same two checks as ios/Packages/RepMileUI/Tools/release-route-check.sh (#98) and the #83 `-isolatedLiveStores` check, one build each:
#   1. conditional compilation: the app builds in Release, so no Release code refers to `DebugPlanStart` (the whole type is `#if DEBUG`);
#   2. strings check: the Release app binaries hold neither the argument, the type nor the shell's `planStartsToday` field (RepMileUI,
#      `#if DEBUG`, QRE #185 P3-1), while the Debug binaries hold all three. The type-name
#      count ('DebugPlanStart', from the Swift metadata) is the load-bearing one: it proves the code is compiled out.
# Simulator only. Usage: ios/App/Composition/Tools/release-plan-start-check.sh [<simulator udid>]   Exit 0 = absent in Release.
# The DerivedData it builds into is removed at the end (AGENTS rule 11).
set -uo pipefail
ROOT="$(git rev-parse --show-toplevel)" || exit 2
cd "$ROOT/ios" || exit 2
DEST="generic/platform=iOS Simulator"; [ -n "${1:-}" ] && DEST="platform=iOS Simulator,id=$1"
DERIVED="$ROOT/ios/.build/DerivedData-plan-start-check"
trap 'rm -rf "$DERIVED"' EXIT
fail=0
for config in Release Debug; do
  log="$ROOT/ios/.build/plan-start-check-$config.log"; mkdir -p "$DERIVED"
  if ! xcodebuild build -project App/RepMile.xcodeproj -scheme RepMile -configuration "$config" -destination "$DEST" -derivedDataPath "$DERIVED" >"$log" 2>&1; then
    echo "$config build: FAILED (see $log)"; grep -E 'error:' "$log" | head -10; exit 1
  fi
  app="$DERIVED/Build/Products/$config-iphonesimulator/RepMile.app"
  bins=("$app/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Info.plist")")
  while IFS= read -r f; do bins+=("$f"); done < <(find "$app" -type f \( -name '*.dylib' -o -path '*/Frameworks/*' \) | sort)
  arg=0 type=0 field=0
  for b in "${bins[@]}"; do
    arg=$((arg + $(strings -a "$b" | grep -c -- '-planStartToday'))); type=$((type + $(strings -a "$b" | grep -c 'DebugPlanStart')))
    field=$((field + $(strings -a "$b" | grep -c 'planStartsToday')))
  done
  echo "$config build: BUILD SUCCEEDED · binaries: $(for b in "${bins[@]}"; do printf '%s ' "${b#$app/}"; done)"
  echo "  '-planStartToday' strings: $arg · 'DebugPlanStart' strings: $type · 'planStartsToday' strings: $field"
  if [ "$config" = Release ] && { [ "$arg" -ne 0 ] || [ "$type" -ne 0 ] || [ "$field" -ne 0 ]; }; then fail=1; fi
  if [ "$config" = Debug ] && { [ "$arg" -eq 0 ] || [ "$type" -eq 0 ] || [ "$field" -eq 0 ]; }; then echo "Debug binaries lack '-planStartToday', 'DebugPlanStart' or 'planStartsToday': the check would not detect it"; fail=1; fi
done
[ $fail -eq 0 ] && echo "result: -planStartToday absent in Release, present in Debug" || echo "result: FAILED"
exit $fail
