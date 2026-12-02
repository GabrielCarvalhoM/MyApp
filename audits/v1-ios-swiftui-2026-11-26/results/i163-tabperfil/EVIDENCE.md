# i163-tabperfil — #163 I16/#145, I17, B5 (front C)

Gates on `94ba0e5c` (QRE #183 fixes + merge of origin/claude/v1-ios-swiftui #170), simulator RepMile-C-4 (iOS 27.2), 01/12:
- RepMileUI unit tests: 354/354 passed (incl. `TabPerfilFidelityTests` 7).
- `sim.sh all --sim RepMile-C-4`: build + launch + tests, 120/120 passed (`sim-manifest.json`, `test-summary.json`); incl. stale error → Plano unverified, + blocked; run resumed during a load error.
- `guard.mjs`: 1708 caminhos alterados · 1708 OK · 0 exigem aprovação · 0 proibidos
- `swift-size.mjs`: 198 arquivos Swift em HEAD · limite 350 · 0 acima do limite fora do baseline

Screenshots (`screenshots/`, half resolution, SHA256SUMS), Figma node in the name, light (claro) and dark (escuro):
507-313 tab bar (Hoje, over scrolled content) · 145 floating CTA · 577-2074 load error (top, scrolled) · 512-985 Perfil · 842-1948 Dados e privacidade (top, scrolled).

Earlier runs on RepMile-C-SwiftUI: 45/48 (a new test's unbounded scroll loop hung; fixed in 8cf0a003), then two runner kills caused by a second agent on the same simulator; not counted.
