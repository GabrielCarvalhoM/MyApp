import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #179 (CCP-ANCHOR-1, SSCTR I179 A): the recent result of 23/24 reaches the engine as a completed run only from the athlete's own answers:
/// the time asked on 23 and "aguentou bem" on 24. Not tolerated: `completed` and `durationMinutes` are omitted (nil, never false). The weekly
/// running minutes of 21 are sent whenever the athlete answered them.
final class OnboardingAnchorTests: XCTestCase {
    private func json(_ d: OnboardingDraft) throws -> [String: Any] {
        guard case .ready(let a) = d.build(athleteId: "a", today: "2026-10-24", startDate: "2026-10-26") else { XCTFail("not built"); return [:] }
        let intake = IntakeRequest(answers: a, asOf: "2026-10-24", timezoneOffsetMinutes: -180, learningConsent: false, mode: .syntheticShadowReference)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: JSONEncoder().encode(intake)) as? [String: Any])
    }
    private func anchor(_ j: [String: Any]) throws -> [String: Any] {
        try XCTUnwrap(((j["athlete"] as? [String: Any])?["performanceAnchors"] as? [[String: Any]])?.first)
    }

    func testAFinishedToleratedRaceIsACompletedRunOfItsTime() throws {
        let a = try anchor(try json(OnboardingTests.lucas()))   // 5 km in 21:48, official, "aguentou bem"
        XCTAssertEqual(a["sport"] as? String, "RUN")
        XCTAssertEqual(a["completed"] as? Bool, true)
        XCTAssertEqual(a["durationMinutes"] as? Double ?? 0, 21.8, accuracy: 0.0001, "21:48 as minutes: the athlete's time, not an estimate")
        XCTAssertEqual(a["seconds"] as? Double, 1308, "the calibration still reads seconds")
        XCTAssertEqual(a["kind"] as? String, "RACE_RESULT")
    }

    func testATrackTimeTrialIsCompletedToo() throws {
        var d = OnboardingTests.lucas(); d.resultMeasure = .track
        let a = try anchor(try json(d))
        XCTAssertEqual(a["kind"] as? String, "TIME_TRIAL"); XCTAssertEqual(a["completed"] as? Bool, true)
    }

    func testNotToleratedIsNeverSaidNotCompleted() throws {
        var d = OnboardingTests.lucas(); d.resultTolerated = false
        let a = try anchor(try json(d))
        XCTAssertEqual(a["sport"] as? String, "RUN")
        XCTAssertEqual(a["tolerated"] as? Bool, false)
        XCTAssertNil(a["completed"], "nil ≠ false: the athlete did not say the race was not finished")
        XCTAssertNil(a["durationMinutes"])
    }

    func testTheWeeklyRunningMinutesAnsweredAreSent() throws {
        let recent = try XCTUnwrap((try json(OnboardingTests.lucas())["athlete"] as? [String: Any])?["recent"] as? [String: Any])
        XCTAssertEqual(recent["runDaysPerWeek"] as? Int, 4)
        XCTAssertEqual(recent["runMinutesPerWeek"] as? Int, 200, "21: the minutes the athlete gave")
        XCTAssertEqual(recent["longestRunMinutes"] as? Int, 80)
    }
}
