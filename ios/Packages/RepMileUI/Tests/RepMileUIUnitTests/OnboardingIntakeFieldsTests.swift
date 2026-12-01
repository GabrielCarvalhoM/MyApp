import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #158: the new onboarding (#101) sends what its screens ask through the CCP-ONB-1 contract (field table
/// `audits/v1-ios-integration-2026-11-26/results/i109-ccp-onb/CCP-ONB-1.md`): only what was asked, nothing zero-filled, and a clinical sign
/// marked on 27 always reaches the engine (§X.1).
final class OnboardingIntakeFieldsTests: XCTestCase {
    private let start = "2026-10-26", today = "2026-10-24"

    private func json(_ d: OnboardingDraft) throws -> [String: Any] {
        guard case .ready(let a) = d.build(athleteId: "a", today: today, startDate: start) else { XCTFail("not built: \(d.build(athleteId: "a", today: today, startDate: start))"); return [:] }
        let intake = IntakeRequest(answers: a, asOf: today, timezoneOffsetMinutes: -180, learningConsent: false, mode: .syntheticShadowReference)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: JSONEncoder().encode(intake)) as? [String: Any])
    }
    private func athlete(_ j: [String: Any]) -> [String: Any] { j["athlete"] as? [String: Any] ?? [:] }
    private func schedule(_ j: [String: Any]) -> [String: Any] { j["schedule"] as? [String: Any] ?? [:] }
    private func goals(_ j: [String: Any]) -> [String: Any] { athlete(j)["goals"] as? [String: Any] ?? [:] }
    private func runGoal(_ j: [String: Any]) -> [String: Any] { goals(j)["run"] as? [String: Any] ?? [:] }
    private func recent(_ j: [String: Any]) -> [String: Any] { athlete(j)["recent"] as? [String: Any] ?? [:] }

    func testLucasSendsHisTimeGoalAndNormalConditions() throws {
        let j = try json(OnboardingTests.lucas())
        let event = try XCTUnwrap(runGoal(j)["event"] as? [String: Any])
        XCTAssertEqual(event["timeGoalMinutes"] as? Double, 44.5, "05: 44:30")
        XCTAssertEqual(j["weeks"] as? Int, 8)
        let anchor = try XCTUnwrap((athlete(j)["performanceAnchors"] as? [[String: Any]])?.first)
        XCTAssertEqual(anchor["conditions"] as? [String], [], "24 Normais")
        XCTAssertEqual(athlete(j)["specialPopulation"] as? [String], [], "Nenhum destes")
        for key in ["knownExercises", "coaching"] { XCTAssertNil(athlete(j)[key], "\(key): its screen is not in the flow") }
        for key in ["temporaryPreference", "sameTurnConfirmed"] { XCTAssertNil(schedule(j)[key], "\(key): its screen is not in the flow") }
    }

    func testWhatIsNotAnsweredIsNotSent() throws {
        var d = OnboardingTests.lucas(); d.goalSkipped = true; d.goalMinutes = nil; d.goalSeconds = nil; d.resultConditions = .heatOrHill
        let j = try json(d)
        XCTAssertNil((runGoal(j)["event"] as? [String: Any])?["timeGoalMinutes"], "Seguir sem meta")
        XCTAssertNil((athlete(j)["performanceAnchors"] as? [[String: Any]])?.first?["conditions"], "Calor ou subida has no single code (§D20)")
    }

    func testStrengthOnlySendsNoRunField() throws {
        var d = OnboardingTests.lucas(); d.choose(train: .strengthOnly)
        XCTAssertEqual(d.holds, [])
        let j = try json(d)
        XCTAssertEqual(runGoal(j)["kind"] as? String, "NONE")
        XCTAssertNil(runGoal(j)["event"])
        XCTAssertNil(j["weeks"], "no race: the engine's own length")
        XCTAssertNil(athlete(j)["runTrainingMonths"])
        XCTAssertEqual((athlete(j)["performanceAnchors"] as? [Any])?.count, 0)
        XCTAssertEqual(Set(recent(j).keys), ["strengthDaysPerWeek"])
        XCTAssertEqual(schedule(j)["runDays"] as? [Int], [])
        for key in ["runMinutes", "longRunMinutes", "longRunDay", "runTurn"] { XCTAssertNil(schedule(j)[key], key) }
        XCTAssertEqual(goals(j)["strength"] as? String, "STRENGTH")
    }

    func testRunOnlySendsNoStrengthField() throws {
        var d = OnboardingTests.lucas(); d.choose(train: .runOnly)
        let j = try json(d)
        XCTAssertEqual(goals(j)["strength"] as? String, "NONE")
        XCTAssertNil(athlete(j)["strengthTrainingMonths"])
        XCTAssertEqual(athlete(j)["equipment"] as? [String], [])
        XCTAssertNil(recent(j)["strengthDaysPerWeek"])
        XCTAssertEqual(schedule(j)["strengthDays"] as? [Int], [])
        for key in ["strengthMinutes", "strengthTurn"] { XCTAssertNil(schedule(j)[key], key) }
        XCTAssertEqual(j["weeks"] as? Int, 8)
    }

    func testNoRaceSendsTheAimAndNoLength() throws {
        var d = OnboardingTests.lucas(); d.choose(aim: .noRace(.regularity))
        let j = try json(d)
        XCTAssertEqual(runGoal(j)["kind"] as? String, "REGULAR")
        XCTAssertNil(runGoal(j)["event"]); XCTAssertNil(j["weeks"])
    }

    /// SSCTR D12: "Já corri e parei" with 2 days sends the days only.
    func testTheBeginnerWhoStoppedSendsOnlyTheDays() throws {
        var d = OnboardingTests.lucas(); d.choose(aim: .noRace(.startRunning)); d.choose(start: .stopped); d.recentRunDaysChoice = .two
        let j = try json(d)
        XCTAssertEqual(recent(j)["runDaysPerWeek"] as? Int, 2)
        XCTAssertNil(recent(j)["runMinutesPerWeek"]); XCTAssertNil(recent(j)["longestRunMinutes"])
        XCTAssertEqual(athlete(j)["runTrainingMonths"] as? Int, 0)
    }

    /// The issue's repro: "Só força", "Dor hoje", confirmed — and the same with the gestação/parto item beside the sign: built and sent with
    /// the sign; the special population is never stated as "none".
    func testAClinicalSignIsNeverHeld() throws {
        for pregnancy in [false, true] {
            var d = OnboardingTests.lucas(); d.choose(train: .strengthOnly); d.toggleCare(.pain)
            if pregnancy { d.toggleCare(.pregnancyOrPostpartum) }
            XCTAssertEqual(d.holds, [])
            let j = try json(d)
            let e = try XCTUnwrap(athlete(j)["eligibility"] as? [String: Any])
            XCTAssertEqual(e["pain"] as? Bool, true)
            XCTAssertNil(e["status"], "never confirmed nonclinical")
            XCTAssertNil(athlete(j)["specialPopulation"], "not stated: omitted, never []")
        }
        var held = OnboardingTests.lucas(); held.toggleCare(.pregnancyOrPostpartum)
        XCTAssertEqual(held.build(athleteId: "a", today: today, startDate: start), .held([.pregnancyCode]), "without a sign: the contract holds it")
    }

    /// A clinical sign reaches the engine even when another answer is missing (the engine screens the sign first).
    func testAClinicalSignWaitsForNoOtherAnswer() throws {
        var d = OnboardingTests.lucas(); d.toggleCare(.injury); d.runMinutes = nil; d.strengthAim = nil
        guard case .ready(let a) = d.build(athleteId: "a", today: today, startDate: start) else { return XCTFail("held") }
        XCTAssertEqual(a.athlete.eligibility.injury, true)
        var plain = OnboardingTests.lucas(); plain.runMinutes = nil
        XCTAssertEqual(plain.build(athleteId: "a", today: today, startDate: start), .incomplete, "without a sign nothing incomplete is sent")
    }
}
