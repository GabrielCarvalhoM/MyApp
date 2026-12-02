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

The waypoint run (`simctl location start` at running speed, a timed recording, the shown distance compared with the route) was **not done**.
It needs the location permission granted: `simctl privacy grant` or a tap on the prompt. The agent's permission system refused that action.
The route and its known length are ready in `simulator-route.py` (501 waypoints, 2499.8 m polyline, synthetic).

## Replays (RunRecorder package, `swift test`: 25/25; `runrecorder-swift-test.txt`)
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
- `sim.sh all --sim RepMile-C-SwiftUI`: 123/123 passed, 0 skipped (`sim-manifest.json`, `test-summary.json`). That is 120 UI tests plus 3 of
  `RepMileAppTests` (app-hosted: `Bundle.main` of RepMile.app declares `UIBackgroundModes ∋ location`, and the generated keys are still merged).
- RepMileUI unit tests: **not run**. `sim.sh test --scheme RepMileUI` fails because sim.sh only drives the app project, where the package
  scheme has no test action. Running `xcodebuild test -scheme RepMileUI` directly on the simulator was refused by the agent's permission
  system. RepMileUI compiles against the change (the `sim.sh all` build). It only reaches RunRecorder through
  `LocalMeasurement(distanceMetres:splitsSeconds:route:)`, which is unchanged: the new field has a default.
- `guard.mjs`: 0 forbidden. `swift-size.mjs`: 0 over the limit.
