import CoreLocation
import Foundation
import XCTest
@testable import RunRecorder

/// A CLLocationManager that records what the source asks and never talks to locationd.
final class FakeLocationManager: CLLocationManager {
    var starts = 0, stops = 0
    override func startUpdatingLocation() { starts += 1 }
    override func stopUpdatingLocation() { stops += 1 }
    override func requestWhenInUseAuthorization() {}
}

/// #191 QRE: a paused run saves power without stopping the stream (P2-4); the active file is written by time, not every few fixes, and
/// the distance is computed once per fix (P3-1), with the recovery after a killed process kept.
@MainActor
final class PauseAndPersistTests: XCTestCase {
    var dir: URL!
    override func setUp() { dir = FileManager.default.temporaryDirectory.appendingPathComponent("rr-pause-\(UUID().uuidString)") }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func fix(_ i: Double, at t: Date) -> Fix { Fix(t: t, lat: -23.55 + i * 0.0001, lon: -46.63, horizontalAccuracy: 5) }

    func testThePausedSourceIsCoarseAndTheRunRestoresItsPrecision() {
        let manager = FakeLocationManager()
        let source = CoreLocationSource(info: ["UIBackgroundModes": ["location"]], manager: manager)
        XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyBest)
        XCTAssertEqual(manager.distanceFilter, kCLDistanceFilterNone)
        source.start()
        source.setIdle(true)
        XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyHundredMeters)
        XCTAssertEqual(manager.distanceFilter, 50)
        XCTAssertEqual(manager.stops, 0, "paused, the stream stays on: nothing is suspended")
        source.setIdle(false)
        XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyBest)
        XCTAssertEqual(manager.distanceFilter, kCLDistanceFilterNone)
        source.stop()
        XCTAssertEqual(manager.stops, 1)
    }

    func testTheRecorderIdlesTheSourceOnPauseAndWakesItOnResume() {
        let clock = TestClock(), src = SimulatedLocationSource()
        let r = RunRecorder(source: src, store: RecordingStore(directory: dir), clock: clock)
        r.start(sessionId: nil, sessionDate: nil, steps: [])
        XCTAssertFalse(src.idle)
        r.pause(); XCTAssertTrue(src.idle); XCTAssertTrue(src.running, "paused: the stream is coarse, not stopped")
        r.resume(); XCTAssertFalse(src.idle)
    }

    func testTheActiveFileIsWrittenByTimeAndAtEveryPause() throws {
        let clock = TestClock(), src = SimulatedLocationSource(), store = RecordingStore(directory: dir)
        let r = RunRecorder(source: src, store: store, clock: clock)
        r.start(sessionId: nil, sessionDate: nil, steps: [])
        for i in 1...20 { clock.advance(1); src.send(fix(Double(i) * 0.4, at: clock.now())) }
        XCTAssertEqual(store.loadActive()?.fixes.count, 0, "20 s: not rewritten for every few fixes")
        for i in 21...30 { clock.advance(1); src.send(fix(Double(i) * 0.4, at: clock.now())) }
        XCTAssertEqual(store.loadActive()?.fixes.count, 25, "written once 25 s have passed")
        clock.advance(1); src.send(fix(12.4, at: clock.now()))
        r.pause()
        XCTAssertEqual(store.loadActive()?.fixes.count, 31, "a pause writes everything")
    }

    /// QRE P1-A: a run ended while paused (finish or discard) or erased never hands its idle mode to the next run in the same process.
    func testANewRunNeverInheritsThePausedPrecision() throws {
        let endings: [(String, (RunRecorder) throws -> Void)] = [
            ("finish + close", { r in r.finish(); r.close() }),
            ("discard", { r in r.discard() }),
            ("erase", { r in try r.eraseAllRecordings() }),
        ]
        for (name, end) in endings {
            let manager = FakeLocationManager()
            let source = CoreLocationSource(info: ["UIBackgroundModes": ["location"]], manager: manager)
            let r = RunRecorder(source: source, store: RecordingStore(directory: dir), clock: TestClock())
            r.start(sessionId: nil, sessionDate: nil, steps: []); r.pause()
            XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyHundredMeters, name)
            try end(r)
            XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyBest, "\(name): stopped at run precision")
            r.start(sessionId: nil, sessionDate: nil, steps: [])
            XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyBest, "\(name): the next run")
            XCTAssertEqual(manager.distanceFilter, kCLDistanceFilterNone, "\(name): the next run")
            try? FileManager.default.removeItem(at: dir)
        }
        let src = SimulatedLocationSource(), r = RunRecorder(source: src, store: RecordingStore(directory: dir), clock: TestClock())
        r.start(sessionId: nil, sessionDate: nil, steps: []); r.pause(); r.discard()
        r.start(sessionId: nil, sessionDate: nil, steps: [])
        XCTAssertFalse(src.idle, "the recorder itself asks every new run for run precision")
    }

    /// After a killed process at most `persistInterval` of fixes is lost; the recording itself, its time and steps come back.
    func testAKilledProcessLosesAtMostTheLastInterval() throws {
        let clock = TestClock(), store = RecordingStore(directory: dir)
        var src: SimulatedLocationSource? = SimulatedLocationSource()
        var r: RunRecorder? = RunRecorder(source: src!, store: store, clock: clock)
        r?.start(sessionId: "w0-run-d1", sessionDate: "2026-11-17", steps: [])
        for i in 1...60 { clock.advance(1); src?.send(fix(Double(i) * 0.4, at: clock.now())) }
        let id = r?.state?.id
        r = nil; src = nil   // the process dies
        let again = RunRecorder(source: SimulatedLocationSource(), store: store, clock: clock)
        again.resumeIfNeeded()
        XCTAssertEqual(again.state?.id, id)
        XCTAssertEqual(again.movingTime, 60, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(again.state?.fixes.count ?? 0, 60 - Int(RunRecorder.persistInterval))
    }

    /// The cached distance belongs to one recording: a new one with as many fixes never reads the previous one's.
    func testTheCachedDistanceIsPerRecording() {
        let clock = TestClock(), src = SimulatedLocationSource()
        let r = RunRecorder(source: src, store: RecordingStore(directory: dir), clock: clock)
        r.start(sessionId: nil, sessionDate: nil, steps: [])
        for i in 1...10 { clock.advance(3); src.send(fix(Double(i), at: clock.now())) }
        XCTAssertEqual(r.measuredMetres ?? 0, 9 * 11.12, accuracy: 0.5)
        r.finish(); r.close()
        r.start(sessionId: nil, sessionDate: nil, steps: [])
        for i in 1...10 { clock.advance(3); src.send(fix(Double(i) * 2, at: clock.now())) }
        XCTAssertEqual(r.measuredMetres ?? 0, 18 * 11.12, accuracy: 0.5)
    }
}
