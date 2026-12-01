import CoachingPresentation
import XCTest
@testable import RepMileUI

/// Founder #120 items 5 and 6: a held send opens the question behind it, a missing answer opens its question, and either comes straight back
/// to 29 once answered, never through the rest of the onboarding.
@MainActor
final class OnboardingReturnTests: XCTestCase {
    private let saturday: () -> Date = { Calendar.current.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 12)) ?? Date() }

    private func atDataUse(_ d: OnboardingDraft, writer: CoachingWriting = FixtureCoachingWriter(store: Repo.store)) -> OnboardingViewModel {
        let m = OnboardingViewModel(writer: writer, store: MemoryOnboardingStore(), athleteId: "i101-athlete", now: saturday)
        m.draft = d
        m.walk(to: .dataUse)
        return m
    }

    func testEachHoldOpensItsQuestion() {
        let flow = OnboardingStep.flow(for: OnboardingTests.lucas())
        XCTAssertEqual(OnboardingViewModel.holdStep(for: .pregnancyCode, in: flow), .care)
    }

    /// The held item of Cuidados: "Revisar resposta" opens 27, and once changed, Continuar is back on 29 (the 28 respiro is not replayed).
    func testReviewingAHoldComesBackTo29() {
        var d = OnboardingTests.lucas(); d.toggleCare(.pregnancyOrPostpartum)
        let m = atDataUse(d)
        XCTAssertFalse(m.canContinue, "held (D02)")
        XCTAssertEqual(m.explainedHold, .pregnancyCode, "1652:2723 draws this reason")
        m.reviewHold()
        XCTAssertEqual(m.step, .care)
        XCTAssertEqual(m.returnTo, .dataUse)
        m.draft.chooseNoCare()
        m.next()
        XCTAssertEqual(m.step, .dataUse)
        XCTAssertNil(m.returnTo)
        XCTAssertTrue(m.canContinue)
    }

    /// QRE #169 P1: a resumed draft with "Dor hoje" confirmed and a race day that is now too close still reaches the engine (the sign is
    /// screened first) and lands on "Retido por segurança"; the stale date never holds it.
    func testAClinicalSignIsNotHeldByAStaleRaceDate() async {
        let w = FixtureCoachingWriter(store: Repo.store)
        let m = atDataUse(OnboardingTests.lucas(), writer: w)
        m.draft.toggleCare(.pain)
        m.draft.raceDay = "2026-10-28"   // resumed later: two days after the start
        XCTAssertTrue(m.raceDateProblem)
        XCTAssertTrue(m.canContinue, "Montar meu plano")
        await m.submit()
        XCTAssertEqual(w.journal.entries.filter { $0.call == "onboard" }.count, 1)
        XCTAssertEqual(m.phase, .outcome(.heldForSafety))
        var plain = OnboardingTests.lucas(); plain.raceDay = "2026-10-28"
        let n = atDataUse(OnboardingTests.lucas(), writer: w); n.draft = plain
        XCTAssertFalse(n.canContinue, "without a sign the stale date still holds (QRE P3-2)")
    }

    /// A change that opens a new question asks it on the way back, and only it (#158: reached from the race day, the review left on 29).
    func testANewlyOpenedQuestionIsAskedOnTheWayBack() {
        var d = OnboardingTests.lucas(); d.choose(train: .runOnly)
        let m = atDataUse(d)
        m.draft.raceDay = "2026-10-28"   // a draft resumed later: the race is now too close (QRE P3-2)
        XCTAssertEqual(m.heldReason, .raceDate(tooClose: true))
        m.reviewHeld()
        XCTAssertEqual(m.step, .raceDate)
        m.draft.raceDay = "2026-12-20"
        m.draft.choose(train: .both)
        m.next()
        XCTAssertNotEqual(m.step, .dataUse, "the strength questions are new")
        XCTAssertFalse(m.draft.answered(m.step))
        let firstNew = m.step
        XCTAssertTrue(OnboardingStep.flow(for: m.draft).contains(firstNew))
    }

    /// #120 item 6: "Responder agora" opens the missing question and comes straight back to 29.
    func testAMissingAnswerComesStraightBack() async throws {
        let json = #"{"ok":true,"status":"ASK","missingInputs":["schedule.runMinutes"],"enrolled":false}"#
        let m = atDataUse(OnboardingTests.lucas(), writer: ScriptedOnboardWriter(try Safety.answer(json)))
        await m.submit()
        XCTAssertEqual(m.missingQuestion(["schedule.runMinutes"]), L.t("ob.duration.title"), "838:4041 names the question")
        XCTAssertEqual(m.missingQuestion(["schedule.runDays"]), "Em quais dias você treina?")
        XCTAssertNil(m.missingQuestion(["asOf"]), "no step asks it: no Responder agora")
        m.review()
        XCTAssertEqual(m.step, .duration)
        m.next()
        XCTAssertEqual(m.step, .dataUse, "not through 12–28 again")
    }

    func testNoHoldNoReview() {
        let m = atDataUse(OnboardingTests.lucas())
        m.reviewHold()
        XCTAssertEqual(m.step, .dataUse)
        XCTAssertNil(m.returnTo)
    }

    /// QRE P3-1: "Revisar respostas" of 838:3972 opens the start of the form and walks on (no return to 29); a race day that fails D04 or
    /// 16 weeks is the date problem and opens 04.
    func testTheNotBuiltReviewPath() async throws {
        let json = #"{"ok":true,"status":"INVALID_INPUT","missingInputs":[],"enrolled":false}"#
        let m = atDataUse(OnboardingTests.lucas(), writer: ScriptedOnboardWriter(try Safety.answer(json)))
        await m.submit()
        XCTAssertEqual(m.phase, .outcome(.notBuilt))
        m.review()
        XCTAssertEqual(m.step, .train)
        XCTAssertNil(m.returnTo, "Revisar respostas walks on")
        XCTAssertFalse(OnboardingViewModel.returnsTo29(after: .notBuilt))
        XCTAssertFalse(OnboardingViewModel.returnsTo29(after: .outsideScope(.unknown)))
        XCTAssertTrue(OnboardingViewModel.returnsTo29(after: .outsideScope(.age)))
        XCTAssertTrue(OnboardingViewModel.returnsTo29(after: .missingAnswer(["schedule.runDays"])))

        let w = ScriptedOnboardWriter(try Safety.answer(json))
        let d = atDataUse(OnboardingTests.lucas(), writer: w)
        await d.submit()
        d.draft.raceDay = "2026-10-29"   // the date problem the engine refused
        d.review()
        XCTAssertEqual(d.step, .raceDate)
        XCTAssertNil(d.returnTo)
    }

    /// QRE P3-2: a stale draft whose race is now too close, past or beyond 16 weeks never builds; 29 says why and reviews 04, then returns.
    func testAStaleRaceDayIsExplainedAndReviewed() async throws {
        let w = ScriptedOnboardWriter(try Safety.answer(#"{"ok":true,"status":"PROPOSED","enrolled":true}"#))
        let m = atDataUse(OnboardingTests.lucas(), writer: w)
        XCTAssertTrue(m.buildable)
        for (day, tooClose) in [("2026-10-29", true), ("2026-10-20", true), ("2027-03-30", false)] {
            m.draft.raceDay = day
            XCTAssertTrue(m.raceDateProblem, day)
            XCTAssertFalse(m.buildable, day)
            XCTAssertFalse(m.canContinue, day)
            XCTAssertEqual(m.heldReason, .raceDate(tooClose: tooClose), day)
        }
        await m.submit()
        XCTAssertEqual(w.calls, 0, "nothing is sent with a race day that no longer fits")
        m.reviewHeld()
        XCTAssertEqual(m.step, .raceDate)
        m.draft.raceDay = "2026-12-20"
        m.next()
        XCTAssertEqual(m.step, .dataUse, "straight back to 29")
        XCTAssertNil(m.heldReason)
        XCTAssertTrue(m.buildable)
    }

    /// `1651:2613` "Entendi" leaves the age outcome for Retomar with the draft kept; the clinical hold never leaves (D24, SSCTR C4).
    func testUnderstoodLeavesTheAgeOutcomeForResume() async throws {
        let base = "Outside the V1 coaching population or event scope: "
        let m = atDataUse(OnboardingTests.lucas(), writer: ScriptedOnboardWriter(try Safety.answer(#"{"ok":true,"status":"UNSUPPORTED","enrolled":false,"reason":""# + base + #"POPULATION_OUTSIDE_V1_AGE_RANGE"}"#)))
        await m.submit()
        XCTAssertEqual(m.phase, .outcome(.outsideScope(.age)))
        m.leaveToResume()
        XCTAssertEqual(m.phase, .resume)
        XCTAssertEqual(m.draft, OnboardingTests.lucas())
        var d = OnboardingTests.lucas(); d.toggleCare(.persistentPain)
        let h = atDataUse(d)
        await h.submit()
        h.leaveToResume()
        XCTAssertEqual(h.phase, .outcome(.heldForSafety), "the clinical hold has no way back to the form")
    }
}
