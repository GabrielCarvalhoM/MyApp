# #127 App icon from the canonical Figma

Figma file `90oyvXHxxBQAvr1netov7S`, page `03 · Marca · nome e logo` (941:23), frame `Marca · logo canônico: Repmile, o corte` (963:156).

| Node | Name | Use |
|---|---|---|
| 963:129 | `Marca/Repmile · ícone do app` (component, 120x120) | AppIcon, `Any` appearance (the only slot shipped) |
| 963:143 | `Marca/Repmile · ícone do app claro` (component, 120x120) | exported as evidence only; not mapped (see below) |

The section `Ícone do app` (963:227) shows 963:129 at 180/120/87/60/40/29 pt and 963:143 once, labelled "claro". No dark-specific or tinted variant exists in the file.

## Export
- `source/figma-export-*.svg`: the Figma SVG export of each component (MCP `download_assets`, svg). Figma includes the page and panel backgrounds around the node; the icon itself is the `Marca/Repmile …` group.
- `source/fullbleed-*.svg`: the same group's layers, unchanged (background rect, `Luz` radial glow, the two `R` paths and their gradients), with only the 26.8 rounded clip removed, because iOS applies its own corner mask to a full-bleed square.
- `source/AppIcon-1024-*.png`: the full-bleed SVG rendered at 1024x1024 by headless Chrome, then redrawn into an RGB context with no alpha (`flatten-and-compare.swift`). `AppIcon-1024-963-129.png` is byte-identical to `ios/App/RepMile/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`.
- Fidelity: each 1024 PNG downsampled to 120 and compared with Figma's own 120 px render (`source/figma-render-120-*.png`) inside the rounded shape: mean absolute difference 1.31/255 (963:129) and 1.04/255 (963:143) per channel; max 66-68 on anti-aliased glyph edges (resampling).
- `sips`: 1024x1024, RGB, hasAlpha: no.

## App
- `ios/App/RepMile/Assets.xcassets` with `AppIcon.appiconset` (single 1024 universal iOS image).
- `project.pbxproj`: `CC00000000000000000127A0` (folder.assetcatalog file reference, main group), `CC00000000000000000127A1` (build file in the app's Resources phase), `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` on the RepMile target, Debug and Release. IDs checked unique before insertion.
- Built bundle: `Assets.car`, `AppIcon60x60@2x.png`, `CFBundleIcons.CFBundlePrimaryIcon.CFBundleIconName = AppIcon`.

## Verification (simulator RepMile-B-HealthKit, FFFE3E2E-56DC-4BC5-A734-8D5F5AA23798)
- `build.log`: BUILD SUCCEEDED (trimmed to the asset-catalog steps; the only warning is the pre-existing AppIntents metadata note).
- `screenshots/home-light.png`, `screenshots/home-dark.png`: Home Screen after install, light and dark appearance; the RepMile icon shows the designed icon in both (no dark slot, so iOS keeps the `Any` icon).
- `unit-tests.txt`: RepMileUI 219/219 passed.
- `gates.txt`: guard and swift-size.

## Open for the Founder
- Mapping of the "claro" variant (963:143). iOS has `Any`, `Dark` and `Tinted` slots, no "light" slot. The file names 963:129 as the app icon and 963:143 as a variant, so 963:129 ships for every appearance. Using 963:143 as `Any` (light Home Screen) and 963:129 as `Dark` is a one-line change to `Contents.json` plus the PNG already exported here, if the Founder wants it.
- No tinted variant in the file; iOS derives the tinted icon from `Any`.
