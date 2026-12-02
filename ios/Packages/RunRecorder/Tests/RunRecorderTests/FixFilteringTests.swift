import CoreLocation
import Foundation
import XCTest
@testable import RunRecorder

/// #191: what reaches the distance and the signal-gap facts — stale, repeated and out-of-order fixes, a standing athlete, the edges of a
/// segment, the source's configuration, and recordings written before the change.
@MainActor
final class FixFilteringTests: XCTestCase {
    var dir: URL!
    override func setUp() { dir = FileManager.default.temporaryDirectory.appendingPathComponent("rr-filter-\(UUID().uuidString)") }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    /// North of the origin by `i` × ~11.1 m, at time `t`.
    func fix(_ i: Double, at t: Date, accuracy: Double = 5) -> Fix { Fix(t: t, lat: -23.55 + i * 0.0001, lon: -46.63, horizontalAccuracy: accuracy) }

    func recorder(_ clock: TestClock, _ src: SimulatedLocationSource) -> RunRecorder {
        let r = RunRecorder(source: src, store: RecordingStore(directory: dir), clock: clock)
        r.start(sessionId: nil, sessionDate: nil, steps: []); return r
    }

    func testAStaleCachedFixFromBeforeTheStartIsNotAPositionOfTheRun() {
        let clock = TestClock(), src = SimulatedLocationSource(), start = clock.now()
        let r = recorder(clock, src)
        src.send(fix(-90, at: start.addingTimeInterval(-600)))   // CoreLocation's last known position, 1 km away, 10 minutes old
        for i in 1...10 { clock.advance(3); src.send(fix(Double(i), at: clock.now())) }
        XCTAssertEqual(r.state?.fixes.count, 10)
        XCTAssertEqual(r.measuredMetres ?? 0, 9 * 11.12, accuracy: 0.5, "no jump from the stale position")
    }

    func testRepeatedAndOutOfOrderFixesAreDropped() {
        let clock = TestClock(), src = SimulatedLocationSource()
        let r = recorder(clock, src)
        clock.advance(3); let a = fix(0, at: clock.now()); src.send(a)
        clock.advance(3); src.send(fix(1, at: clock.now()))
        src.send(fix(1, at: clock.now()))                          // the same fix twice
        src.send(fix(-3, at: clock.now().addingTimeInterval(-2)))  // late, from before the last one
        clock.advance(3); src.send(fix(2, at: clock.now()))
        XCTAssertEqual(r.state?.fixes.count, 3)
        XCTAssertEqual(r.measuredMetres ?? 0, 2 * 11.12, accuracy: 0.5, "no zigzag")
    }

    /// Distance filter none: a standing athlete keeps receiving fixes, so a stop is never a gap; the GPS error of the replay model (slow
    /// bias + 0.3 m jitter) barely counts while standing, because a leg needs 5 m from the last counted fix.
    func testStandingStillIsNeitherAGapNorMuchDistance() {
        let clock = TestClock(), src = SimulatedLocationSource()
        var drifts: [Double] = []
        for seed in 1...20 as ClosedRange<UInt64> {                 // 90 s at a crossing, 20 noise draws
            var rng = SeededRandom(seed: seed), bias = 0.0
            let rho = exp(-1.0 / 120), drive = 3 * sqrt(1 - rho * rho)
            let r = recorder(clock, src)
            for _ in 0..<90 {
                clock.advance(1); bias = rho * bias + drive * rng.gaussian()
                src.send(Fix(t: clock.now(), lat: -23.55 + (bias + 0.3 * rng.gaussian()) / 111_195, lon: -46.63, horizontalAccuracy: 5))
            }
            XCTAssertEqual(r.signalGaps, [], "a stop is not a gap")
            drifts.append(r.measuredMetres ?? 0)
            r.discard()
        }
        print("#191 standing 90 s, counted drift over 20 draws: max \(Int(drifts.max()!.rounded())) m, mean \(String(format: "%.1f", drifts.reduce(0, +) / 20)) m")
        XCTAssertLessThanOrEqual(drifts.reduce(0, +) / 20, 5, "on average less than one 5 m step in 90 s")
    }

    func testGapsAtTheStartAndEndOfASegmentCountNothing() throws {
        let clock = TestClock(), src = SimulatedLocationSource(), start = clock.now()
        let r = recorder(clock, src)
        clock.advance(25)
        for i in 0..<20 { clock.advance(1); src.send(fix(Double(i) * 0.3, at: clock.now(), accuracy: i < 5 ? 65 : 6)) }  // accuracy settles
        let lastFix = clock.now()
        clock.advance(40)
        let gaps = try XCTUnwrap(r.finish()).local.signalGaps
        XCTAssertEqual(gaps.count, 2)
        XCTAssertEqual(gaps[0].start, start); XCTAssertEqual(gaps[0].seconds, 31, accuracy: 0.001, "until the first usable fix")
        XCTAssertNil(gaps[0].chordMetres)
        XCTAssertEqual(gaps[1].start, lastFix); XCTAssertEqual(gaps[1].seconds, 40, accuracy: 0.001)
        XCTAssertNil(gaps[1].chordMetres)
    }

    func testAPauseIsNotAGapAndANewSegmentHasItsOwnEdges() throws {
        let clock = TestClock(), src = SimulatedLocationSource()
        let r = recorder(clock, src)
        for i in 0..<5 { clock.advance(1); src.send(fix(Double(i) * 0.3, at: clock.now())) }
        r.pause(); clock.advance(600)                               // ten minutes paused: not a gap
        r.resume()
        for i in 0..<5 { clock.advance(1); src.send(fix(50 + Double(i) * 0.3, at: clock.now())) }
        XCTAssertEqual(r.signalGaps, [])
        XCTAssertEqual(r.state?.segmentSpans?.count, 2)
        clock.advance(12)
        XCTAssertEqual(r.signalGaps.count, 1, "live: the running segment counts up to now")
        XCTAssertEqual(try XCTUnwrap(r.finish()).local.signalGaps.count, 1)
    }

    func testARecordingWrittenBeforeTheChangeStillLoads() throws {
        let clock = TestClock(), src = SimulatedLocationSource()
        let r = recorder(clock, src)
        for i in 0..<5 { clock.advance(3); src.send(fix(Double(i), at: clock.now())) }
        r.pause()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(r.state)) as? [String: Any])
        json["segmentSpans"] = nil
        let old = try JSONDecoder().decode(RecordingState.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(old.segmentSpans)
        XCTAssertEqual(Geo.gaps(old.fixes, spans: old.segmentSpans, now: nil), [])
        XCTAssertEqual(Geo.distance(old.fixes), 4 * 11.12, accuracy: 0.5)
    }

    func testTheSourceConfigurationFollowsTheInfoPlist() {
        let with = LocationConfiguration(info: ["UIBackgroundModes": ["audio", "location"]])
        XCTAssertTrue(with.backgroundUpdates)
        XCTAssertFalse(with.pausesAutomatically, "CoreLocation never pauses a run by itself")
        XCTAssertEqual(with.distanceFilter, kCLDistanceFilterNone)
        XCTAssertFalse(LocationConfiguration(info: nil).backgroundUpdates, "no Info.plist: nothing assumed")
        XCTAssertFalse(LocationConfiguration(info: ["UIBackgroundModes": "location"]).backgroundUpdates, "a string, not the array iOS reads")
        XCTAssertFalse(LocationConfiguration(info: ["UIBackgroundModes": ["fetch"]]).backgroundUpdates)
        XCTAssertTrue(CoreLocationSource(info: ["UIBackgroundModes": ["location"]]).configuration.backgroundUpdates)
        XCTAssertFalse(CoreLocationSource(info: [:]).configuration.backgroundUpdates)
    }

    /// The permission prompt still open: CoreLocation already reports kCLErrorDenied, but nothing was denied ("não solicitada", not
    /// "desligada nos Ajustes"). Denied only when the authorisation says so.
    func testADeniedErrorBeforeTheAnswerIsNotADenial() {
        let denied = CLError(.denied), unknown = CLError(.locationUnknown)
        XCTAssertEqual(CoreLocationSource.state(after: denied, authorization: .notDetermined), .notRequested)
        XCTAssertEqual(CoreLocationSource.state(after: denied, authorization: .denied), .denied)
        XCTAssertEqual(CoreLocationSource.state(after: denied, authorization: .restricted), .denied)
        XCTAssertEqual(CoreLocationSource.state(after: denied, authorization: .authorizedAlways), .noSignal)
        XCTAssertEqual(CoreLocationSource.state(after: unknown, authorization: .notDetermined), .noSignal, "no fix yet: no signal, never denied")
    }
}
