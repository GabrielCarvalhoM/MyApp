#!/bin/bash
# Note (coordinator, 02/12): from now on tests run only through tools/orchestration/sim.sh (machine-wide slots); this script calls xcodebuild directly and was used once on 2aa19c35.
# #176 #177 captures: runs PlanI176UITests on one simulator in light and dark (PT-BR) and exports the named screenshots ("i176|i177|i181 <Figma node> …")
# to captures/<claro|escuro>/ at half resolution, with SHA256SUMS. Every screenshot is a real simulator capture of the fixture composition.
#   audits/v1-ios-swiftui-2026-11-26/results/i176-fixes/captures.sh <simulator name> [claro|escuro ...]
set -uo pipefail
SIM="${1:?simulator name}"; shift
ROOT="$(git rev-parse --show-toplevel)"; OUTDIR="$ROOT/audits/v1-ios-swiftui-2026-11-26/results/i176-fixes/captures"
UDID="$(xcrun simctl list devices | sed -n "s/.*$SIM (\([0-9A-F-]*\)).*/\1/p" | head -1)"; [ -n "$UDID" ] || { echo "no simulator $SIM" >&2; exit 2; }
MODES=("$@"); [ ${#MODES[@]} -gt 0 ] || MODES=(claro escuro)
TMP="$(mktemp -d)"; status=0
xcrun simctl bootstatus "$UDID" -b >/dev/null || { echo "could not boot $SIM" >&2; exit 2; }
for m in "${MODES[@]}"; do
  xcrun simctl ui "$UDID" appearance "$([ "$m" = escuro ] && echo dark || echo light)" || exit 1
  rb="$TMP/$m.xcresult"
  # At most five UI suites on this Mac at once (AGENTS.md rule 5, Founder 01/12).
  while [ "$(pgrep -f '^/Applications/Xcode[^ ]*/xcodebuild .*test' | wc -l | tr -d ' ')" -ge 5 ]; do sleep 20; done
  ( cd "$ROOT/ios/App" && xcodebuild test -project RepMile.xcodeproj -scheme RepMile -destination "platform=iOS Simulator,id=$UDID" \
      -derivedDataPath "$ROOT/ios/.build/DerivedData-C" -only-testing:RepMileUITests/PlanI176UITests -only-testing:RepMileUITests/TodayFocusUITests -resultBundlePath "$rb" >"$TMP/$m.log" 2>&1 )
  rc=$?; echo "$m: xcodebuild exit $rc · $(grep -E 'Executed [0-9]+ tests' "$TMP/$m.log" | tail -1 | sed 's/^[[:space:]]*//')"
  [ $rc -eq 0 ] || status=1
  mkdir -p "$TMP/$m" "$OUTDIR/$m"
  xcrun xcresulttool export attachments --path "$rb" --output-path "$TMP/$m" >/dev/null
  node -e '
    const fs=require("fs"),path=require("path"),[dir,out,mode]=process.argv.slice(1);
    for (const t of JSON.parse(fs.readFileSync(path.join(dir,"manifest.json"),"utf8")))
      for (const a of t.attachments) {
        if (!(a.suggestedHumanReadableName||"").match(/^i1(7[67]|81) /)) continue;   // only the named captures
        const name=a.suggestedHumanReadableName.replace(/_\d+_[0-9A-F-]+(\.png)$/i,"").replace(/\.png$/,"").replace(/[:·\/]/g,"-").replace(/\s+/g," ").trim();
        fs.copyFileSync(path.join(dir,a.exportedFileName), path.join(out,name+" · "+mode+".png"));
      }' "$TMP/$m" "$OUTDIR/$m" "$m"
  for f in "$OUTDIR/$m"/*.png; do w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}'); [ "$w" -gt 700 ] && sips --resampleWidth $((w / 2)) "$f" >/dev/null; done
done
( cd "$OUTDIR" && find . -name '*.png' -print0 | sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
rm -rf "$TMP"
exit $status
