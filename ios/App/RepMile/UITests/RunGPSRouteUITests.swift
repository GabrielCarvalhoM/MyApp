import CoreLocation
import XCTest

/// #191: a run recorded with the real CoreLocation source while the simulator's location walks a SYNTHETIC 2.5 km curvy route at running
/// pace (no real person's track: the repository is public). The app spends three minutes in the background mid-route (the screen-lock
/// case of the bug), on the curvy part of the loop: 810 m of path whose straight line is 518 m. The distance on screen must match the
/// route: shown with one decimal, "2,5 km" means 2.45–2.55 km, within 2% of 2.4998 km. Without the location background mode the app is
/// suspended there and shows 2,2 km (the negative control recorded in the #191 evidence).
/// Also #191: while the permission prompt is open the screen says "não pedida", never "desligada nos Ajustes".
///
/// Opt-in (~10 min, QRE P2-1): it runs only with `RM_GPS_ROUTE=1` in the runner (`sim.sh --gps-route` exports
/// `TEST_RUNNER_RM_GPS_ROUTE=1`). Otherwise the class has no test at all instead of a skipped one, so `sim.sh all` (which fails any skip)
/// stays green, and `sim.sh --only` of this class without the flag runs nothing and fails ("no tests ran").
/// Do not add any other test to this class: without the flag the whole class is empty, so a test added here would silently never run.
final class RunGPSRouteUITests: XCTestCase {
    static var enabled: Bool { ProcessInfo.processInfo.environment["RM_GPS_ROUTE"] == "1" }
    override class var defaultTestSuite: XCTestSuite { enabled ? super.defaultTestSuite : XCTestSuite(name: "RunGPSRouteUITests (opt-in: --gps-route)") }

    override func setUp() { continueAfterFailure = false; executionTimeAllowance = 900 }

    /// The replay route of the RunRecorder package (`SyntheticTrack`): an ellipse with two wiggles around an arbitrary origin, 2500 m.
    struct Route {
        static let origin = (lat: -23.55, lon: -46.63), metresPerDegLat = 111_195.0
        let points: [CLLocationCoordinate2D]
        let cumulative: [Double]
        var length: Double { cumulative.last! }

        init(length target: Double = 2500, samples: Int = 20_000) {
            func line(_ k: Double) -> [CLLocationCoordinate2D] {
                (0...samples).map { i in
                    let u = 2 * Double.pi * Double(i) / Double(samples)
                    let x = (330 * cos(u) + 35 * cos(7 * u)) * k, y = (250 * sin(u) + 30 * sin(5 * u)) * k
                    return CLLocationCoordinate2D(latitude: Self.origin.lat + y / Self.metresPerDegLat,
                                                  longitude: Self.origin.lon + x / (Self.metresPerDegLat * cos(Self.origin.lat * .pi / 180)))
                }
            }
            func lengths(_ l: [CLLocationCoordinate2D]) -> [Double] {
                var acc = [0.0]
                for (a, b) in zip(l, l.dropFirst()) {
                    acc.append(acc.last! + CLLocation(latitude: a.latitude, longitude: a.longitude).distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)))
                }
                return acc
            }
            let scale = target / lengths(line(1)).last!
            points = line(scale); cumulative = lengths(points)
        }

        func at(_ metres: Double) -> CLLocationCoordinate2D {
            let d = min(max(0, metres), length)
            var lo = 0, hi = cumulative.count - 1
            while hi - lo > 1 { let m = (lo + hi) / 2; if cumulative[m] <= d { lo = m } else { hi = m } }
            let f = cumulative[hi] > cumulative[lo] ? (d - cumulative[lo]) / (cumulative[hi] - cumulative[lo]) : 0
            return CLLocationCoordinate2D(latitude: points[lo].latitude + f * (points[hi].latitude - points[lo].latitude),
                                          longitude: points[lo].longitude + f * (points[hi].longitude - points[lo].longitude))
        }
    }

    private func move(to c: CLLocationCoordinate2D) {
        XCUIDevice.shared.location = XCUILocation(location: CLLocation(coordinate: c, altitude: 760, horizontalAccuracy: 5, verticalAccuracy: 5,
                                                                       timestamp: Date()))
    }

    @MainActor
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "i191 \(name)"; a.lifetime = .keepAlways; add(a)
    }

    /// The number shown in a "2,5 km" label, in km.
    private func km(_ label: String) -> Double? {
        guard let r = label.range(of: #"[0-9]+,[0-9]"#, options: .regularExpression) else { return nil }
        return Double(label[r].replacingOccurrences(of: ",", with: "."))
    }

    @MainActor
    func testA25KmRouteWithThreeCurvyMinutesInTheBackgroundIsMeasuredWithin2Percent() throws {
        try XCTSkipUnless(Self.enabled, "opt-in: sim.sh --gps-route (RM_GPS_ROUTE=1)")   // if a filter ever reaches the method directly
        let route = Route(), speed = 4.5   // 3:42 per km
        let app = XCUIApplication()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let allow = springboard.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'Durante o Uso' OR label CONTAINS[c] 'While Using'")).firstMatch
        // A prompt left open by an earlier launch would take the next tap (its "Não Permitir" sits where "Começar" is): answer it first.
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        app.resetAuthorizationStatus(for: .location)   // the prompt every time: a fresh install's path
        move(to: route.at(0))
        // Real CoreLocation (no -simulatedLocation); a recording store of its own, never resumed by another launch.
        app.launchArguments = ["-scenario", "today", "-recordingStore", "i191-route-\(UUID().uuidString)", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        XCTAssertFalse(allow.waitForExistence(timeout: 2), "no prompt before the run starts")
        app.buttons["today-start"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["run-timer"].waitForExistence(timeout: 10))

        // The permission prompt (system alert), asked by the run's start. While it is open nothing was denied.
        XCTAssertTrue(allow.waitForExistence(timeout: 15), "the when-in-use prompt")
        Thread.sleep(forTimeInterval: 3)   // CoreLocation's early kCLErrorDenied arrives within ~2 s of the start
        shot("01 prompt aberto")
        XCTAssertFalse(app.descendants(matching: .any)["run-location-DENIED"].exists, "the prompt is open: not 'desligada nos Ajustes'")
        XCTAssertTrue(app.descendants(matching: .any)["run-location-NOT_REQUESTED"].exists, "not answered yet: 'não pedida'")
        allow.tap()

        // A few seconds standing at the start: the first fix arrives.
        for _ in 0..<5 { move(to: route.at(0)); Thread.sleep(forTimeInterval: 1) }
        XCTAssertTrue(app.descendants(matching: .any)["run-location-GOOD"].waitForExistence(timeout: 10), "GPS active before running")
        shot("02 GPS ativo")

        let seconds = Int((route.length / speed).rounded(.up)), background = 190..<370
        let t0 = Date()
        for k in 0...seconds {
            let wait = t0.addingTimeInterval(Double(k)).timeIntervalSinceNow
            if wait > 0 { Thread.sleep(forTimeInterval: wait) }
            move(to: route.at(Double(k) * speed))
            if k == background.lowerBound { XCUIDevice.shared.press(.home); Thread.sleep(forTimeInterval: 1); shot("03 app em segundo plano") }
            if k == background.upperBound { app.activate(); XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10)) }
        }
        for _ in 0..<3 { move(to: route.at(route.length)); Thread.sleep(forTimeInterval: 1) }

        let distance = app.descendants(matching: .any)["run-local-distance"]
        XCTAssertTrue(distance.waitForExistence(timeout: 5))
        shot("04 fim da rota")
        let shown = try XCTUnwrap(km(distance.label), "a distance is shown: \(distance.label)")
        print("#191 simulator route: true \(String(format: "%.1f", route.length)) m, shown \(shown) km (\(distance.label))")
        XCTAssertEqual(shown, 2.5, accuracy: 0.001, "2,5 km shown: measured within 2.45–2.55 km of a 2.4998 km route")
        XCTAssertTrue(app.descendants(matching: .any)["run-location-GOOD"].exists)

        // Leave nothing running: pause, end, discard.
        app.buttons["run-pause"].tap()
        app.buttons["run-finish"].tap()
        app.buttons["Descartar sem salvar"].firstMatch.tap()
    }
}
