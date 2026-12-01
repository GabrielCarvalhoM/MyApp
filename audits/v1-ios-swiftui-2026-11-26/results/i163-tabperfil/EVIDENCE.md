# i163-tabperfil — #163 I16/#145, I17, B5 (front C)

Gates on `518d71be` (merge of origin/claude/v1-ios-swiftui), simulator RepMile-C-4 (iOS 27.2), 01/12:
- RepMileUI unit tests: 350/350 passed (incl. `TabPerfilFidelityTests` 6, `DebugRouteTests` profile/data).
- `sim.sh all --sim RepMile-C-4`: build + launch + tests, 118/118 passed (`sim-manifest.json`, `test-summary.json`).
- `guard.mjs`: 1675 caminhos alterados · 1675 OK · 0 exigem aprovação · 0 proibidos
- `swift-size.mjs`: 194 arquivos Swift em HEAD · limite 350 · 0 acima do limite fora do baseline

Screenshots (`screenshots/`, half resolution, SHA256SUMS), Figma node in the name, light (claro) and dark (escuro):
507-313 tab bar (Hoje, over scrolled content) · 145 floating CTA · 577-2074 load error (top, scrolled) · 512-985 Perfil · 842-1948 Dados e privacidade (top, scrolled).

Earlier runs on RepMile-C-SwiftUI: 45/48 (a new test's unbounded scroll loop hung; fixed in 8cf0a003), then two runner kills caused by a second agent on the same simulator; not counted.
