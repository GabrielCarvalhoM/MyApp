# i191-gps — #191 GPS distance under-measured with the screen locked (front C, RunRecorder)

## Root cause (confirmed)
`project.pbxproj` declared `INFOPLIST_KEY_UIBackgroundModes = location` with `GENERATE_INFOPLIST_FILE = YES`. Xcode does not support that
key in a generated Info.plist and drops it without a warning. Built from base `9f172ec9` (origin/claude/v1-ios-swiftui), `RepMile.app/Info.plist`
has no `UIBackgroundModes`, in the simulator build and in the device build made the way `verified.sh device` makes it (Release,
`generic/platform=iOS`): `plist-before-simulator.txt`, `plist-before-device.txt`. `CoreLocationSource.start()` therefore never enabled
background updates. With When-In-Use and the screen locked, iOS suspends the app, no fix arrives, and `Geo.distance` joins the last fix
before the suspension to the first fix after it in a straight line.

After the fix, both builds carry `UIBackgroundModes => [location]`. The diff against "before" is that key only: `plist-after-simulator.txt`
(Debug) and `plist-after-device.txt` (Release, `CODE_SIGNING_ALLOWED=NO`).

## Runtime proof in the simulator (`simulator-corelocation-log.txt`)
`sim.sh run --arg -route --arg run` ran the fixture app with the real `CoreLocationSource`. The app's own CoreLocation log shows:
- `setAllowsBackgroundLocationUpdates: 1`;
- `#backgroundActivitySession successfully created`;
- `setPausesLocationUpdatesAutomatically: 0`;
- `setDistanceFilter: -1`;
- `setDesiredAccuracy: -1` (Best);
- activity type 3 (fitness).

The screenshot shows the system permission prompt (`screenshots/`, half resolution).

## Simulator route run (`RunGPSRouteUITests`, `sim.sh test --only`, 1/1, 587 s; `route-ui-manifest.json`, `screenshots/i191-0*`)
Fixture `today`: Longão started from Hoje, with the real CoreLocation source (no `-simulatedLocation`).
1. The when-in-use prompt is accepted through the springboard. While it is open, the screen shows "Localização não pedida" and never
   "desligada nos Ajustes" (`i191-01`).
2. `XCUIDevice.shared.location` then walks the same synthetic 2.5 km curvy loop at 4.5 m/s, one point per second, timestamped now.
3. From second 150 to second 270 the app is in the background (home button, `i191-03`).

Result: **2,5 km shown for a 2500.0 m route** (`i191-04`). The display has one decimal, so the measured distance is 2.45 to 2.55 km, within 2%.
The GPS is still active at the end.

## Location state while the prompt is open (fixed)
CoreLocation reports `kCLErrorDenied` (log: "Location access was denied; but not bailing early") as soon as updates start before the
answer. `didFailWithError` mapped that error straight to `.denied` ("desligada nos Ajustes"). The authorisation now decides:
- `.notRequested` until the athlete answers;
- `.denied` only when the authorisation is denied or restricted.

Updates asked before the answer are started again once authorised. Unit test: `testADeniedErrorBeforeTheAnswerIsNotADenial`.

## Replays (RunRecorder package, `swift test`: 26/26; `runrecorder-swift-test.txt`)
All tracks are synthetic: a parametric loop (ellipse plus wiggles) scaled to 2.5 km, sampled at 1 Hz at 3.3 m/s. The noise is seeded: an AR(1)
bias (3 m, τ 120 s), plus jitter (0.3 to 0.6 m), plus 2% imprecise fixes (45 m), which are dropped.

| Case | True | Measured | Error |
|---|---|---|---|
| (a) whole stream | 2499 m | 2496 m | −0.16% |
| (a) 5 more seeds, jitter 0.3 to 0.6 m | 2499 m | 2503 to 2520 m | +0.13 to +0.80% |
| (b) without the background mode, 6 min locked | 2499 m | 1937 m | −22.5%: the straight line (632 m) replaces 1188 m of path; 1 gap of 360 s reported |
| (c) the app's real `ios/App/RepMile/Info.plist` | 2499 m | 2496 m | −0.16%, no gap |

Standing still for 90 s with the same noise model, over 20 draws, is never a gap. The counted drift averages 0.8 m (max 5 m).
Not asserted: with an independent jitter of 1.0 m per second, the error reaches +2.9 to +3.5% (an over-count, from the noise).

## Gates
- `sim.sh all --sim RepMile-C-SwiftUI` on `b7b6e037`: **124/124** passed, 0 skipped (`sim-manifest.json`, `test-summary.json`; the route run inside it again shows 2,5 km). That is 121 UI tests (incl. `RunGPSRouteUITests`) plus 3 of
  `RepMileAppTests` (app-hosted: `Bundle.main` of RepMile.app declares `UIBackgroundModes ∋ location`, and the generated keys are still merged).
- RepMileUI unit tests: **354/354** (`sim.sh test --package ios/Packages/RepMileUI`, on `6a003660`; later commits do not touch packages) (`unit-manifest.json`).
- `guard.mjs`: 0 forbidden. `swift-size.mjs`: 0 over the limit.
