#!/bin/bash
# The Founder's verified build (#148). `claude/v1-verified` only moves forward, to an integration commit whose post-integration pass is
# recorded as PASS in specs/v1/VALIDATION.md. The Founder keeps a checkout of it outside the agents' worktrees and builds it on the iPhone.
#   verified.sh status                 the verified commit, its record line and the state of the local checkout
#   verified.sh sync                   bring the checkout ($REPMILE_VERIFIED_DIR, default ~/Documents/RepMile-Verified) to origin/claude/v1-verified
#                                      (created on first use; refuses local changes; never touches other worktrees)
#   verified.sh device [--debug]       build the checkout for a connected iPhone and install it (Release by default: no test seams). The team id
#                                      is read from ~/.config/repmile/development-team (command line only, never in project.pbxproj: contract §9)
#   verified.sh advance <sha>          orchestrator only: move claude/v1-verified to <sha> (on origin/claude/v1-ios-integration, descendant of the
#                                      current verified commit, PASS row in VALIDATION.md), then sync
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
DIR="${REPMILE_VERIFIED_DIR:-$HOME/Documents/RepMile-Verified}"
BR=claude/v1-verified; INT=claude/v1-ios-integration; LEDGER="$REPO/specs/v1/VALIDATION.md"
die() { echo "verified: $*" >&2; exit 1; }
record() { grep -E "^\| \`${1:0:8}[0-9a-f]*\` .*\| PASS \|" "$LEDGER" 2>/dev/null | head -1; }

sync() {
  git -C "$REPO" fetch -q origin "$BR" || die "origin/$BR does not exist yet (no verified commit)"
  local want; want="$(git -C "$REPO" rev-parse "origin/$BR")"
  if [ ! -e "$DIR/.git" ]; then
    git -C "$REPO" worktree add -q --detach "$DIR" "$want"; echo "verified: checkout created at $DIR"
  else
    [ -z "$(git -C "$DIR" status --porcelain)" ] || { git -C "$DIR" status --short | head -20; die "local changes in $DIR: nothing was updated (commit nothing there; set the team with the device command, not in Xcode)"; }
    git -C "$DIR" merge-base --is-ancestor HEAD "$want" || die "$DIR is not behind $BR (moved by hand?); nothing was updated"
    git -C "$DIR" checkout -q --detach "$want"
  fi
  echo "verified: $DIR at $(git -C "$DIR" log --oneline -1)"
}

case "${1:-status}" in
  status)
    git -C "$REPO" fetch -q origin "$BR" 2>/dev/null || { echo "no verified commit yet"; exit 0; }
    v="$(git -C "$REPO" rev-parse "origin/$BR")"; echo "verified: $(git -C "$REPO" log --oneline -1 "$v")"
    echo "record:   $(record "$v" || true)"
    [ -e "$DIR/.git" ] && echo "checkout: $DIR at $(git -C "$DIR" rev-parse --short HEAD)$([ "$(git -C "$DIR" rev-parse HEAD)" = "$v" ] && echo ' (current)' || echo ' (behind: run sync)')" || echo "checkout: none (run sync)";;
  sync) sync;;
  device)
    cfg=Release; [ "${2:-}" = --debug ] && cfg=Debug
    [ -e "$DIR/.git" ] || die "no checkout: run sync first"
    team="$(tr -d '[:space:]' < "$HOME/.config/repmile/development-team" 2>/dev/null || true)"
    [ -n "$team" ] || die "write your Apple team id to ~/.config/repmile/development-team (Xcode → Settings → Accounts)"
    js="$(mktemp)"; xcrun devicectl list devices --json-output "$js" >/dev/null 2>&1 || true
    dev="$(node -e 'const r=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")).result?.devices??[];
      const d=r.find(d=>d.hardwareProperties?.platform==="iOS"&&d.hardwareProperties?.deviceType==="iPhone"&&["wired","localNetwork"].includes(d.connectionProperties?.transportType)&&d.deviceProperties?.developerModeStatus==="enabled");
      if(d)console.log(d.identifier)' "$js" 2>/dev/null || true)"; rm -f "$js"
    [ -n "$dev" ] || die "no connected iPhone (cable or the same network, Developer Mode on)"
    dd="$DIR/ios/.build/DD-device"
    ( cd "$DIR/ios/App" && xcodebuild -project RepMile.xcodeproj -scheme RepMile -configuration "$cfg" -destination 'generic/platform=iOS' \
        -derivedDataPath "$dd" -allowProvisioningUpdates DEVELOPMENT_TEAM="$team" build -quiet ) || die "build failed"
    app="$(find "$dd/Build/Products/$cfg-iphoneos" -maxdepth 1 -name '*.app' | head -1)"
    # #191: without the location background mode the iPhone suspends a run when the screen locks and the distance collapses to chords.
    plutil -extract UIBackgroundModes json -o - "$app/Info.plist" 2>/dev/null | grep -q '"location"' \
      || die "the built app has no UIBackgroundModes=location (#191); not installing"
    "$REPO/tools/device-lock/with-device.sh" integration --wait -- xcrun devicectl device install app --device "$dev" "$app" >/dev/null && echo "verified: installed $(git -C "$DIR" rev-parse --short HEAD) ($cfg) on the iPhone";;
  advance)
    sha="${2:?sha}"; git -C "$REPO" fetch -q origin "$INT"; sha="$(git -C "$REPO" rev-parse "$sha^{commit}")"
    git -C "$REPO" merge-base --is-ancestor "$sha" "origin/$INT" || die "$sha is not on $INT"
    [ -n "$(record "$sha")" ] || die "no PASS row for ${sha:0:8} in specs/v1/VALIDATION.md"
    if git -C "$REPO" fetch -q origin "$BR" 2>/dev/null; then
      git -C "$REPO" merge-base --is-ancestor "origin/$BR" "$sha" || die "$sha does not descend from the current verified commit"
    fi
    git -C "$REPO" push -q origin "$sha:refs/heads/$BR"; echo "verified: $BR → ${sha:0:8}"; sync;;
  *) sed -n 2,11p "$0"; exit 2;;
esac
