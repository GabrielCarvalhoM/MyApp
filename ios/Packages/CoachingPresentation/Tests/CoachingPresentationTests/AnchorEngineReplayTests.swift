import XCTest
@testable import CoachingPresentation

#if os(macOS)
/// CCP-ANCHOR-1 (#179, SSCTR I179 A): the onboarding's recent result, ENCODED BY SWIFT, through the real boundary, with what the engine READ.
/// Before, the anchor carried no `sport` / `completed` / `durationMinutes`, so the engine's recent-race reading (`r6-intake` V1CP E2) never
/// fired from the app. Now a finished, tolerated result reaches it complete; an untolerated one does not (nil, never false), and the
/// calibration reads the same evidence either way. With CCP_ONB_REPLAY_DIR set, the input and the engine's answers are kept as evidence.
final class AnchorEngineReplayTests: XCTestCase {
    typealias Case = EndToEndBoundaryTests.Case
    /// "Já corri e parei" style: two days, minutes and longest run not asked (SSCTR D12), so the longest recent run is unknown.
    static func stopped(_ anchors: [PerformanceAnchor]) -> OnboardingAnswers {
        OnboardingEngineReplayTests.onlyRun(goal: "GENERAL", months: 0,
                                            recent: RecentTraining(strengthDaysPerWeek: nil, runDaysPerWeek: 2, runMinutesPerWeek: nil, longestRunMinutes: nil))
            .with { $0.athlete.performanceAnchors = anchors }
    }
    /// A runner who answered 21 (days, minutes, longest run): the weekly minutes reach the engine and set the class.
    static func current(_ anchors: [PerformanceAnchor]) -> OnboardingAnswers {
        OnboardingEngineReplayTests.onlyRun(goal: "GENERAL", months: 36,
                                            recent: RecentTraining(strengthDaysPerWeek: nil, runDaysPerWeek: 3, runMinutesPerWeek: 150, longestRunMinutes: 60))
            .with { $0.athlete.performanceAnchors = anchors }
    }
    /// 10 km in 50:00 on 1 Nov (12 days before the intake's 13 Nov), official, RPE 8.
    static func race(tolerated: Bool, complete: Bool) -> PerformanceAnchor {
        PerformanceAnchor(id: "a-10k", kind: "RACE_RESULT", distance: "10K", seconds: 3000, date: "2026-11-01", measurement: "OFFICIAL", rpe: 8,
                          tolerated: tolerated, conditions: [], sport: complete ? "RUN" : nil, completed: complete && tolerated ? true : nil,
                          durationMinutes: complete && tolerated ? 50 : nil)
    }
    static let cases: [Case] = [
        OnboardingEngineReplayTests.journey("A0-before-anchor-incomplete", stopped([race(tolerated: true, complete: false)]), ["presentation"]),
        OnboardingEngineReplayTests.journey("A1-anchor-complete", stopped([race(tolerated: true, complete: true)]), ["presentation"]),
        OnboardingEngineReplayTests.journey("A2-not-tolerated", stopped([race(tolerated: false, complete: true)]), ["presentation"]),
        OnboardingEngineReplayTests.journey("A3-weekly-minutes-answered", current([race(tolerated: true, complete: true)]), ["presentation"]),
    ]

    func testTheRecentResultNowReachesTheEngineComplete() throws {
        let r = try OnboardingEngineReplayTests.run(Self.cases, evidence: "anchor")
        func read(_ n: String) throws -> AnyJSON { try XCTUnwrap(r[n]?[1].answer, n) }
        func recentRun(_ n: String) throws -> AnyJSON? { try read(n)["canonical"]?["athlete"]?["recentRun"] }
        func raceDisclosed(_ n: String) throws -> Bool { try XCTUnwrap(try read(n)["uncertainty"]?.array).contains { $0["field"]?.string == "performanceAnchors" } }
        for c in Self.cases {
            XCTAssertEqual(try JSONDecoder().decode(BoundaryAnswer.self, from: try XCTUnwrap(r[c.name]?[0].answer).data()).planOutcome, .planCreated, c.name)
        }
        // Transport: the keys Swift wrote.
        let sent = try XCTUnwrap(r["A1-anchor-complete"]?[0].received)
        XCTAssertEqual(sent["athleteKeys"]?.strings?.contains("performanceAnchors"), true)

        // Before (the app's earlier anchor): the engine cannot read the race.
        XCTAssertEqual(try recentRun("A0-before-anchor-incomplete")?["longestFromRace"], nil)
        XCTAssertFalse(try raceDisclosed("A0-before-anchor-incomplete"))
        // After: a finished, tolerated 50-min race is read as a recent run of 50 min (V1CP E2), and disclosed.
        XCTAssertEqual(try recentRun("A1-anchor-complete")?["longestFromRace"], .number(50))
        XCTAssertTrue(try raceDisclosed("A1-anchor-complete"))
        // QRE #184 P3: the race read changes no week-1 dose for this athlete (the dose rule is SSCTR I179 B, a Core CCP).
        XCTAssertEqual(try read("A0-before-anchor-incomplete")["firstWeekRun"], try read("A1-anchor-complete")["firstWeekRun"])
        // Not tolerated: `completed` omitted, nothing read as exposure.
        XCTAssertEqual(try recentRun("A2-not-tolerated")?["longestFromRace"], nil)
        XCTAssertFalse(try raceDisclosed("A2-not-tolerated"))
        // Answered weekly minutes reach the engine and decide the class; the race is not needed for the longest run (engine rule).
        XCTAssertEqual(try recentRun("A3-weekly-minutes-answered")?["runMinutesPerWeek"], .number(150))
        XCTAssertEqual(try recentRun("A3-weekly-minutes-answered")?["longestRunMinutes"], .number(60))
        XCTAssertEqual(try recentRun("A3-weekly-minutes-answered")?["longestFromRace"], nil)

        // The calibration reads the same evidence with or without the new keys (it reads `seconds`; a missing `completed` is completed).
        func calibration(_ n: String) throws -> AnyJSON? { r[n]?[2].answer["readings"]?["runCalibration"] }
        let before = try XCTUnwrap(try calibration("A0-before-anchor-incomplete")), after = try XCTUnwrap(try calibration("A1-anchor-complete"))
        XCTAssertEqual(before["status"], after["status"])
        XCTAssertEqual(before["evidence"], after["evidence"])
        XCTAssertEqual(before["paceBands"], after["paceBands"])
    }
}

private extension OnboardingAnswers {
    func with(_ f: (inout OnboardingAnswers) -> Void) -> OnboardingAnswers { var a = self; f(&a); return a }
}
#endif
