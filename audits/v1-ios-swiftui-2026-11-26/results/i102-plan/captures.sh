#!/bin/bash
# #102 captures: runs PlanCapturesUITests on one simulator per configuration (appearance × language, plus PT-BR dark at accessibility-large and XXXL)
# and exports the named screenshots to captures/<config>/ (half resolution, SHA256SUMS). Screens are reached by accessibility identifiers
# and, for session details, the Debug `-route session/<id>` of #98; every screenshot is a real simulator capture, none is drawn.
#   audits/v1-ios-swiftui-2026-11-26/results/i102-plan/captures.sh <simulator name> [config ...]
#   config: claro-pt-BR escuro-pt-BR claro-en escuro-en claro-es escuro-es escuro-pt-BR-a11y escuro-pt-BR-xxxl   (default: all)
#   -a11y = accessibility-large (UICTContentSizeCategoryAccessibilityL) · -xxxl = extra-extra-extra-large (UICTContentSizeCategoryXXXL)
set -uo pipefail
SIM="${1:?simulator name}"; shift
ROOT="$(git rev-parse --show-toplevel)"; OUTDIR="$ROOT/audits/v1-ios-swiftui-2026-11-26/results/i102-plan/captures"
UDID="$(xcrun simctl list devices | sed -n "s/.*$SIM (\([0-9A-F-]*\)).*/\1/p" | head -1)"; [ -n "$UDID" ] || { echo "no simulator $SIM" >&2; exit 2; }
CONFIGS=("$@"); [ ${#CONFIGS[@]} -gt 0 ] || CONFIGS=(claro-pt-BR escuro-pt-BR claro-en escuro-en claro-es escuro-es escuro-pt-BR-a11y escuro-pt-BR-xxxl)
TMP="$(mktemp -d)"; status=0
xcrun simctl bootstatus "$UDID" -b >/dev/null || { echo "could not boot $SIM" >&2; exit 2; }
for c in "${CONFIGS[@]}"; do
  mode="${c%%-*}"; rest="${c#*-}"; size=""
  case "$rest" in
    *-a11y) lang="${rest%-a11y}"; size="UICTContentSizeCategoryAccessibilityL";;
    *-xxxl) lang="${rest%-xxxl}"; size="UICTContentSizeCategoryXXXL";;
    *) lang="$rest";;
  esac
  xcrun simctl ui "$UDID" appearance "$([ "$mode" = escuro ] && echo dark || echo light)" || { echo "$c: appearance not set" >&2; exit 1; }
  rb="$TMP/$c.xcresult"
  # At most two UI suites on this Mac at once (AGENTS.md rule 5).
  while [ "$(pgrep -f 'xcodebuild.*test' | wc -l | tr -d ' ')" -ge 2 ]; do sleep 20; done
  ( cd "$ROOT/ios/App" && TEST_RUNNER_REPMILE_LANG="$lang" TEST_RUNNER_REPMILE_TEXT_SIZE="$size" xcodebuild test -project RepMile.xcodeproj -scheme RepMile \
      -destination "platform=iOS Simulator,id=$UDID" -derivedDataPath "$ROOT/ios/.build/DD-i102-ui" \
      -only-testing:RepMileUITests/PlanCapturesUITests -resultBundlePath "$rb" >"$TMP/$c.log" 2>&1 )
  rc=$?; echo "$c: xcodebuild exit $rc · $(grep -E 'Executed [0-9]+ tests' "$TMP/$c.log" | tail -1 | sed 's/^[[:space:]]*//')"
  [ $rc -eq 0 ] || status=1
  mkdir -p "$TMP/$c" "$OUTDIR/$c"
  xcrun xcresulttool export attachments --path "$rb" --output-path "$TMP/$c" >/dev/null
  node -e '
    const fs=require("fs"),path=require("path"),[dir,out]=process.argv.slice(1);
    for (const t of JSON.parse(fs.readFileSync(path.join(dir,"manifest.json"),"utf8")))
      for (const a of t.attachments) {
        if (!(a.suggestedHumanReadableName||"").startsWith("i102 ")) continue;   // only the named captures, never failure diagnostics
        const name=(a.suggestedHumanReadableName||a.exportedFileName).replace(/_\d+_[0-9A-F-]+(\.png)$/i,"$1").replace(/[:·\/]/g,"-").replace(/\s+/g," ").trim();
        fs.copyFileSync(path.join(dir,a.exportedFileName), path.join(out,name.endsWith(".png")?name:name+".png"));
      }' "$TMP/$c" "$OUTDIR/$c"
done
xcrun simctl ui "$UDID" appearance light
rm -rf "$TMP"
# Half resolution for the repository (603 × 1311), then one checksum list for every capture.
find "$OUTDIR" -name '*.png' -exec sips -Z 1311 {} \; >/dev/null
( cd "$OUTDIR" && find . -name '*.png' | LC_ALL=C sort | while IFS= read -r f; do shasum -a 256 "$f"; done > SHA256SUMS )
exit $status
