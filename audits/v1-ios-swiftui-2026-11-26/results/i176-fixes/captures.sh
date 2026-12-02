#!/bin/bash
# #176 #177 #181 captures: exports the named screenshots ("i176|i177|i181 <Figma node> …") of PlanI176UITests from the Tests.xcresult of a
# `tools/orchestration/sim.sh` run (tests run only through sim.sh: machine-wide slots, Founder 02/12) to captures/<claro|escuro>/ at half
# resolution, with SHA256SUMS. Every screenshot is a real simulator capture of the fixture composition.
#   audits/v1-ios-swiftui-2026-11-26/results/i176-fixes/captures.sh <claro|escuro> <path/to/Tests.xcresult> [<claro|escuro> <xcresult> ...]
set -uo pipefail
ROOT="$(git rev-parse --show-toplevel)"; OUTDIR="$ROOT/audits/v1-ios-swiftui-2026-11-26/results/i176-fixes/captures"
TMP="$(mktemp -d)"
while [ $# -ge 2 ]; do
  m="$1"; rb="$2"; shift 2
  rm -rf "$OUTDIR/$m"; mkdir -p "$TMP/$m" "$OUTDIR/$m"
  xcrun xcresulttool export attachments --path "$rb" --output-path "$TMP/$m" >/dev/null || { echo "no attachments in $rb" >&2; exit 1; }
  node -e '
    const fs=require("fs"),path=require("path"),[dir,out,mode]=process.argv.slice(1);
    for (const t of JSON.parse(fs.readFileSync(path.join(dir,"manifest.json"),"utf8")))
      for (const a of t.attachments) {
        if (!(a.suggestedHumanReadableName||"").match(/^i1(7[67]|81) /)) continue;   // only the named captures
        const name=a.suggestedHumanReadableName.replace(/_\d+_[0-9A-F-]+(\.png)$/i,"").replace(/\.png$/,"").replace(/[:·\/]/g,"-").replace(/\s+/g," ").trim();
        fs.copyFileSync(path.join(dir,a.exportedFileName), path.join(out,name+" · "+mode+".png"));
      }' "$TMP/$m" "$OUTDIR/$m" "$m"
  for f in "$OUTDIR/$m"/*.png; do w=$(sips -g pixelWidth "$f" | awk '/pixelWidth/{print $2}'); [ "$w" -gt 700 ] && sips --resampleWidth $((w / 2)) "$f" >/dev/null; done
  echo "$m: $(ls "$OUTDIR/$m" | wc -l | tr -d ' ') captures from $rb"
done
( cd "$OUTDIR" && find . -name '*.png' -print0 | sort -z | xargs -0 shasum -a 256 > SHA256SUMS )
rm -rf "$TMP"
