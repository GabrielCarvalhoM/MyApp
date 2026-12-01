# UNVERIFIED PREVIEW (2026-12-01): Founder test build. Not verified and never merged anywhere.

Branch `claude/v1-preview-2026-12-01`. This is a test build only, not the verified build. Nothing here goes to the integration or front branches.

## What is merged
- `claude/v1-ios-integration-i158-onboarding-contract` (#169: integration + sync C 4 with its QRE fixes + #158 + audit #163 onboarding items)
- `claude/v1-ios-swiftui` at c98c510e (front C, with #165: #160 and #159)
- `claude/v1-ios-swiftui` at dbfcbe67 (#167 included), `claude/v1-ios-swiftui-i163-histprog` (#168). `-i163-tabperfil` was merged and then reverted (no gate run of its own).
- `claude/v1-ios-integration-i151-ccp-plan2` at 973c0183 (CCP-PLAN-2 phase A, with D24 #150 and #117), forced in for this preview

## Not merged
- `claude/v1-ios-integration-i18-live-journeys` (#18): its `LiveTestCase` drives the old onboarding. It conflicts with the sync C 4 split (`LiveOnboardingDriver`) and would need rework.
- `claude/v1-ios-swiftui-i163-run`: absent at merge time.

## Engine bundle: not the recorded one
- `CoachingCore/` is plan2's, byte-identical. The facade is integration's (`app-projections.mjs` with CCP-ONB-1).
- `build.sh --twice` on this tree gives bundle sha256 `de2a9f851edf3c4a…` (BundlePin `de2a9f851edf3c4ae02d71d4a93bdd062796c7ede46e46c7e1547cc6824f294e`). This is NOT the bundle that REPMILE-COACHINGCORE-V1-CCPPLAN2-RECHECK-AMENDMENT-7 binds.
- `v1-ccpplan2-recheck-amendment.mjs --check` therefore fails: "the production bundle is not the one the record binds". This is expected for this unverified combination.
- Shared fixtures that the merged tree no longer reproduces (`build.sh` check): `P-week-plan.json`, `onb-marathon-preparatory-onboard.json`, `onb-marathon-preparatory-week-plan.json`, `onb-marathon-block-onboard.json`, `onb-marathon-block-week-plan.json`, `onb-time-goal-onboard.json`, `onb-time-goal-presentation.json`, `onb-every-field-onboard.json`, `onb-every-field-plan.json`, `onb-only-strength-onboard.json`, `onb-only-strength-plan.json` (plus `hr5r-carried.json`, not reproduced as before). They are listed, not fixed.

## Gates
Proven by the gates (CoachingCore `npm test`, CoachingHost `swift test`, RepMileUI unit, `sim.sh all --sim RepMile-C-3` with the live journeys against the real engine). Results are in `preview-gates.txt`.
