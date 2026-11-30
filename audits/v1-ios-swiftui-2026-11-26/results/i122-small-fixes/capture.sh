#!/bin/bash
# #122 race-card captures (#129 item 3): run from a CLEAN tree, so every manifest records uncommittedFiles: 0. The runs write under the
# gitignored ios/.build/; only when all are done are they copied into captures/ here (the copy is what makes the tree dirty, afterwards).
#   SIM_SH=<orchestration worktree>/tools/orchestration/sim.sh audits/.../i122-small-fixes/capture.sh
set -euo pipefail
ROOT="$(git rev-parse --show-toplevel)"; cd "$ROOT"
HERE=audits/v1-ios-swiftui-2026-11-26/results/i122-small-fixes
SIM_SH="${SIM_SH:?set SIM_SH to tools/orchestration/sim.sh}"
dirty="$(git status --porcelain)"
[ -z "$dirty" ] || { echo "capture: the tree is not clean, refusing:"; echo "$dirty"; exit 1; }
RUN=ios/.build/i122-captures; rm -rf "$RUN"; mkdir -p "$RUN"
sha="$(git rev-parse --short HEAD)"; index="$RUN/captures-index.txt"
echo "# sim.sh run captures on $sha, RepMile-INT, clean tree (fidelity judged by the visual-ux-reviewer, not here)" > "$index"
# screen · scenario: blocked = the engine's 12-week plan in week 2 (the #122 "BaseConstrução" case); today = the valid plan.
for spec in "20-hoje-prova-12-semanas-bloqueado:blocked" "20-hoje-prova-12-semanas:today"; do
  screen="${spec%%:*}"; scenario="${spec##*:}"
  for cond in "light pt_BR default" "dark pt_BR default" "light pt_BR accessibility-large" "dark pt_BR accessibility-large" \
              "dark en_US default" "dark es_ES default"; do
    read -r appearance locale size <<<"$cond"
    name="$appearance-$locale"; [ "$size" = default ] || name="$name-$size"
    out="$RUN/$screen/$name"
    args=(run --sim RepMile-INT --appearance "$appearance" --locale "$locale" --out "$out" --label "i122 $screen $cond"
          --arg -scenario --arg "$scenario" --arg -route --arg today/race)
    [ "$size" = default ] || args+=(--content-size "$size")
    if bash "$SIM_SH" "${args[@]}" > "$RUN/last.log" 2>&1; then r=ok; else r=FAILED; fi
    rm -f "$out/build.log"
    dirty_now="$(node -e 'console.log(require(process.argv[1]).git.uncommittedFiles)' "$ROOT/$out/manifest.json")"
    echo "$screen/$name · $r · $sha · $appearance · $locale · $size · uncommittedFiles=$dirty_now · -scenario $scenario -route today/race" >> "$index"
  done
done
rm -rf "$HERE/captures"; mkdir -p "$HERE/captures"
cp -R "$RUN"/20-* "$HERE/captures/"; cp "$index" "$HERE/captures-index.txt"
cat "$HERE/captures-index.txt"
