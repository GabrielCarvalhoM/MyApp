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
        while m.step != .dataUse {
            let before = m.step
            m.next()
            if m.sheet == .confirmCare { m.confirmCare() }
            if m.step == before { XCTFail("stuck at \(before)"); break }
        }
        return m
    }

    func testEachHoldOpensItsQuestion() {
        var flow = OnboardingStep.flow(for: OnboardingTests.lucas())
        XCTAssertEqual(OnboardingViewModel.holdStep(for: .singleSport, in: flow), .train)
        XCTAssertEqual(OnboardingViewModel.holdStep(for: .noRaceWeeks, in: flow), .runAim)
        XCTAssertEqual(OnboardingViewModel.holdStep(for: .pregnancyCode, in: flow), .care)
        var beginner = OnboardingTests.lucas(); beginner.choose(aim: .noRace(.startRunning)); beginner.choose(start: .stopped)
        flow = OnboardingStep.flow(for: beginner)
        XCTAssertEqual(OnboardingViewModel.holdStep(for: .beginnerRecent, in: flow), .runRecentDays)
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

    /// A change that opens a new question asks it on the way back, and only it.
    func testANewlyOpenedQuestionIsAskedOnTheWayBack() {
        var d = OnboardingTests.lucas(); d.choose(train: .runOnly)
        let m = atDataUse(d)
        XCTAssertNil(m.explainedHold, "no drawn reason for D05: the 29 link is not offered")
        m.reviewHold(.singleSport)
        XCTAssertEqual(m.step, .train)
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
}
