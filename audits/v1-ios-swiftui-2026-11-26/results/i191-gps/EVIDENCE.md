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

## Simulator route run (`RunGPSRouteUITests`, opt-in, `sim.sh test --only … --gps-route` on `a9caf3ed`, clean tree; `route-ui-manifest.json`, `screenshots/i191-0*`)
Fixture `today`: Longão started from Hoje, with the real CoreLocation source (no `-simulatedLocation`).
1. The when-in-use prompt is accepted through the springboard. While it is open, the screen shows "Localização não pedida" and never
   "desligada nos Ajustes" (`i191-01`).
2. `XCUIDevice.shared.location` then walks the same synthetic 2.5 km curvy loop at 4.5 m/s, one point per second.
3. From second 190 to second 370 the app is in the background (home button, `i191-03`), on the curvy part of the loop: 810 m of path whose
   straight line is 518 m.

Result: **2,5 km shown for a 2500.0 m route** (`i191-04`). The display has one decimal, so the measured distance is 2.45 to 2.55 km, within 2%.

**Negative control** (`negative-control.txt`, local only, never committed): the same test on a build without `INFOPLIST_FILE` (the guard
phase removed and the Debug assert disabled for that build). The built app has no `UIBackgroundModes`. The test **fails**, showing **2,2 km**
(`screenshots/i191-controle-negativo-sem-modo-de-fundo-2-2-km.png`), as the chord predicts: −292 m.

The test is opt-in (~10 min). It runs only with `RM_GPS_ROUTE=1` (`sim.sh --gps-route`). Otherwise its class contributes no test, so a
normal `sim.sh all` neither runs nor skips it.

## Build guard (`build-guard.txt`)
A Run Script phase on RepMile reads `$(TARGET_BUILD_DIR)/$(INFOPLIST_PATH)`, declared as its input, and fails the build without
`UIBackgroundModes=location`.
- With the project settings: Debug simulator and Release `generic/platform=iOS` pass.
- With `INFOPLIST_FILE` emptied: both fail with `error: #191 …`.

## Pause and persistence (QRE P2-4, P3-1)
- **Paused:** the source goes to `kCLLocationAccuracyHundredMeters` with a 50 m distance filter. The stream stays on and nothing is
  suspended. `resume()` restores Best with no filter.
- **Running:** the active file is rewritten at most every 25 s, and at once on start, pause, resume, finish and step changes. After a
  killed process, at most the last 25 s of fixes are lost.
- **Distance:** computed once per fix, cached per recording.
- Tests: `PauseAndPersistTests` (6).
- **QRE P1-A (fixed in `8fdce374`):** a run that ends while paused (finish, discard or erase) no longer hands its idle mode to the next run
  in the same process. `CoreLocationSource.start()`/`stop()` restore Best with no filter, and `RunRecorder.start()` asks `setIdle(false)`.
  Test: `testANewRunNeverInheritsThePausedPrecision`.

## Location state while the prompt is open (fixed)
CoreLocation reports `kCLErrorDenied` (log: "Location access was denied; but not bailing early") as soon as updates start before the
answer. `didFailWithError` mapped that error straight to `.denied` ("desligada nos Ajustes"). The authorisation now decides:
- `.notRequested` until the athlete answers;
- `.denied` only when the authorisation is denied or restricted.

Updates asked before the answer are started again once authorised. Unit test: `testADeniedErrorBeforeTheAnswerIsNotADenial`.

## Replays (RunRecorder package, `swift test`: 31/31; `runrecorder-swift-test.txt`)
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

## Gates after the merge of `origin/claude/v1-ios-swiftui` (7dcc591d: #187, #190, #203), HEAD `5fa83c29`, clean tree
- pbxproj: the ID lists of both sides were united (`CC…01/02/03/0E`). `INFOPLIST_FILE`, the `191AD` phase, `RepMileAppTests`, `PlanI176UITests`
  and `StartDateUITests` are all kept.
- RunRecorder `swift test`: **32/32**. RepMileUI unit tests: **399/399** (`unit-manifest.json`).
- `sim.sh all --sim RepMile-C-SwiftUI`: **133/133**, 0 skipped (`sim-manifest.json`, `test-summary.json`).
- `sim.sh test --only RepMileUITests/RunGPSRouteUITests --gps-route`: **1/1**, 2,5 km for 2500.0 m (`route-ui-manifest.json`).
- Built `RepMile.app`: `UIBackgroundModes: ["location"]` (`plist-after-merge.txt`).

## Gates after QRE P1-A (`8fdce374`, clean tree, package-only change)
- RunRecorder `swift test`: **32/32**.
- RepMileUI unit tests: **354/354**.
- Run execution, focused (`sim.sh test --only RepMileUITests/RunScreenUITests --only RepMileUITests/ExecutionAndSafetyTests`): **13/13**
  (`run-focused-manifest.json`).

## Gates (HEAD `a9caf3ed`, clean tree; later commits are evidence only)
- RunRecorder `swift test`: **31/31**.
- RepMileUI unit tests: **354/354** (`sim.sh test --package ios/Packages/RepMileUI`).
- `sim.sh all --sim RepMile-C-SwiftUI`: **123/123**, 0 skipped. That is 120 UI tests plus 3 of
  `RepMileAppTests` (app-hosted: `Bundle.main` of RepMile.app declares `UIBackgroundModes ∋ location`, and the generated keys are still
  merged). The opt-in route test is not part of it.
- `sim.sh test --only RepMileUITests/RunGPSRouteUITests --gps-route`: **1/1**, 2,5 km.
- `guard.mjs`: 0 forbidden. `swift-size.mjs`: 0 over the limit.
