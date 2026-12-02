import Foundation
import XCTest
@testable import RunRecorder

/// #191 replays of a synthetic ~2.5 km curvy route at 1 Hz through the real `RunRecorder` and `Geo` (criterion: ≤ 3% from the true length).
/// (a) the whole stream; (b) the stream cut by a 6-minute suspension (the app without the background mode, screen locked): the distance is the
/// straight-line lower bound and the gap is reported; (c) the app's real Info.plist: background updates on, nothing cut, no gap.
@MainActor
final class TrackReplayTests: XCTestCase {
    var dir: URL!
    override func setUp() { dir = FileManager.default.temporaryDirectory.appendingPathComponent("rr-replay-\(UUID().uuidString)") }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    let track = SyntheticTrack()
    let t0 = Date(timeIntervalSince1970: 1_795_000_000)

    /// The app's own `ios/App/RepMile/Info.plist` (the file Xcode merges into RepMile.app; `RepMileAppTests` checks the built app).
    static var appInfoPlist: [String: Any]? {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }   // …/ios
        url.appendPathComponent("App/RepMile/Info.plist")
        return (try? Data(contentsOf: url)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any] }
    }

    /// Feeds `fixes` through a recorder on a clock that follows them, then finishes one second after the last fix of the route.
    func record(_ fixes: [Fix], end: Date) -> FinishedRecording? {
        let clock = TestClock(); clock.t = t0
        let src = SimulatedLocationSource()
        let r = RunRecorder(source: src, store: RecordingStore(directory: dir), clock: clock)
        r.start(sessionId: nil, sessionDate: nil, steps: [])
        for f in fixes { clock.t = f.t; src.send(f) }
        clock.t = end
        return r.finish()
    }

    func endOf(_ fixes: [Fix]) -> Date { fixes.last!.t.addingTimeInterval(1) }

    func testA_CurvyRouteAt1HzWithNoiseIsWithin3Percent() throws {
        XCTAssertEqual(track.trueMetres, 2500, accuracy: 0.5)
        let fixes = GPSModel().fixes(on: track, from: t0)
        let done = try XCTUnwrap(record(fixes, end: endOf(fixes)))
        let measured = try XCTUnwrap(done.local.distanceMetres)
        let error = (measured - track.trueMetres) / track.trueMetres
        print("#191 replay (a): true \(Int(track.trueMetres)) m, measured \(Int(measured.rounded())) m, error \(String(format: "%+.2f", error * 100))%")
        XCTAssertLessThanOrEqual(abs(error), 0.03)
        XCTAssertEqual(done.local.signalGaps, [], "a continuous stream has no gap")
        XCTAssertEqual(done.local.splitsSeconds.count, 2, "two full kilometres")
    }

    /// The same, over several noise draws and a harsher jitter: the error stays inside 3% (evidence of robustness, not tuned to one seed).
    func testA_HoldsAcrossSeedsAndJitter() throws {
        for (seed, jitter) in [(1, 0.3), (2, 0.3), (3, 0.3), (4, 0.6), (5, 0.6)] as [(UInt64, Double)] {
            let fixes = GPSModel(jitterSigma: jitter, seed: seed).fixes(on: track, from: t0)
            try? FileManager.default.removeItem(at: dir)
            let measured = try XCTUnwrap(record(fixes, end: endOf(fixes))?.local.distanceMetres)
            let error = (measured - track.trueMetres) / track.trueMetres
            print("#191 replay (a) seed \(seed) jitter \(jitter) m: measured \(Int(measured.rounded())) m, error \(String(format: "%+.2f", error * 100))%")
            XCTAssertLessThanOrEqual(abs(error), 0.03, "seed \(seed), jitter \(jitter)")
        }
    }

    func testB_SixMinuteSuspensionCountsTheChordAndReportsTheGap() throws {
        let fixes = GPSModel().fixes(on: track, from: t0)
        let lockedFrom = t0.addingTimeInterval(240), lockedUntil = lockedFrom.addingTimeInterval(360)
        let withoutMode = LocationConfiguration(info: [:])
        XCTAssertFalse(withoutMode.backgroundUpdates)
        let cut = delivered(fixes, lockedFrom: lockedFrom, lockedUntil: lockedUntil, configuration: withoutMode)
        XCTAssertEqual(fixes.count - cut.count, 359)
        let done = try XCTUnwrap(record(cut, end: endOf(fixes)))
        let measured = try XCTUnwrap(done.local.distanceMetres)

        // The path inside the gap is unknown: the distance holds only the straight line across it, never an invented path.
        let speed = GPSModel().speed, arcStart = 240 * speed, arcEnd = 600 * speed
        let chord = track.chord(from: arcStart, to: arcEnd)
        let expected = track.trueMetres - (arcEnd - arcStart) + chord
        print("#191 replay (b): true \(Int(track.trueMetres)) m, measured \(Int(measured.rounded())) m (straight line across the gap: true chord "
              + "\(Int(chord.rounded())) m of \(Int((arcEnd - arcStart).rounded())) m run), lower-bound estimate \(Int(expected.rounded())) m")
        XCTAssertLessThan(measured, track.trueMetres * 0.8, "the suspension visibly cuts the distance (the bug of #191)")
        XCTAssertEqual(measured, expected, accuracy: track.trueMetres * 0.03, "the chord, nothing interpolated")
        XCTAssertLessThanOrEqual(measured, track.trueMetres * 1.03, "never more than was run")

        let gap = try XCTUnwrap(done.local.signalGaps.first)
        XCTAssertEqual(done.local.signalGaps.count, 1)
        XCTAssertEqual(gap.segment, 0)
        XCTAssertEqual(gap.start, lockedFrom); XCTAssertEqual(gap.end, lockedUntil)
        XCTAssertEqual(gap.seconds, 360, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(gap.chordMetres), chord, accuracy: 15, "the chord between the fixes either side (GPS error ≤ a few metres)")
    }

    func testC_TheAppsInfoPlistKeepsTheStreamAliveWithTheScreenLocked() throws {
        let info = try XCTUnwrap(Self.appInfoPlist, "ios/App/RepMile/Info.plist must exist and parse")
        let configuration = LocationConfiguration(info: info)
        XCTAssertTrue(configuration.backgroundUpdates, "the app's Info.plist declares UIBackgroundModes = [location]")
        let fixes = GPSModel().fixes(on: track, from: t0)
        let lockedFrom = t0.addingTimeInterval(240), lockedUntil = lockedFrom.addingTimeInterval(360)
        let kept = delivered(fixes, lockedFrom: lockedFrom, lockedUntil: lockedUntil, configuration: configuration)
        XCTAssertEqual(kept.count, fixes.count, "no fix lost while locked")
        let done = try XCTUnwrap(record(kept, end: endOf(fixes)))
        let measured = try XCTUnwrap(done.local.distanceMetres)
        print("#191 replay (c): true \(Int(track.trueMetres)) m, measured \(Int(measured.rounded())) m with the screen locked 6 min")
        XCTAssertLessThanOrEqual(abs(measured - track.trueMetres) / track.trueMetres, 0.03)
        XCTAssertEqual(done.local.signalGaps, [])
    }
}
