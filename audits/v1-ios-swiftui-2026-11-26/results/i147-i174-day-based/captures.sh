#!/bin/bash
# #147 B / #174 A / #192 A captures: exports the named screenshots of DayBasedUITests ("i147 <Figma node> …", "i174 …", "i192 …") from the
# .xcresult of a `sim.sh` run (machine slots, deadlines and retries are sim.sh's; Founder 02/12) into screenshots/ at half resolution,
# suffixed with the appearance, then rewrites SHA256SUMS. Light: the `sim.sh all` gate run; dark: `sim.sh test --appearance dark`.
#   audits/v1-ios-swiftui-2026-11-26/results/i147-i174-day-based/captures.sh <Tests.xcresult> <claro|escuro>
set -uo pipefail
RB="${1:?xcresult}"; MODE="${2:?claro|escuro}"
ROOT="$(git rev-parse --show-toplevel)"; OUTDIR="$ROOT/audits/v1-ios-swiftui-2026-11-26/results/i147-i174-day-based/screenshots"
TMP="$(mktemp -d)"; mkdir -p "$OUTDIR"
xcrun xcresulttool export attachments --path "$RB" --output-path "$TMP" >/dev/null || { echo "export failed" >&2; exit 1; }
rm -f "$OUTDIR"/*-"$MODE".png
node -e '
  const fs=require("fs"),path=require("path"),[dir,out,mode]=process.argv.slice(1);let n=0;
  for (const t of JSON.parse(fs.readFileSync(path.join(dir,"manifest.json"),"utf8")))
    for (const a of t.attachments) {
      const s=a.suggestedHumanReadableName||""; if (!/^i1(47|74|88|92) /.test(s)) continue;   // only the named captures
      const name=s.replace(/_\d+_[0-9A-F-]+(\.png)$/i,"").replace(/\.png$/,"").replace(/[:·\/]/g,"-").replace(/\s+/g,"-").trim();
      fs.copyFileSync(path.join(dir,a.exportedFileName), path.join(out,name+"-"+mode+".png")); n++;
    }
  console.log(mode+": "+n+" captures");' "$TMP" "$OUTDIR" "$MODE"
for f in "$OUTDIR"/*-"$MODE".png; do w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}'); [ "$w" -gt 700 ] && sips --resampleWidth $((w / 2)) "$f" >/dev/null; done
( cd "$OUTDIR" && find . -name '*.png' -print0 | sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
rm -rf "$TMP"
