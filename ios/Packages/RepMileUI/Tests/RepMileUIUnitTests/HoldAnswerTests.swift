import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #160: the engine's HOLD (ok: true) is an answer, never the operational error. Before week 1 the real engine holds a "Não estou 100%"
/// declaration (captures `nf-hold-before-week1*`, `Tools/capture-engine.mjs` §7; replay
/// `audits/v1-ios-swiftui-2026-11-26/results/i158-fixes/scratch/i160-hold-before-week1.mjs`): nothing recorded, the view NEEDS_INPUT.
@MainActor
final class HoldAnswerTests: XCTestCase {
    private func capture(_ name: String) throws -> BoundaryAnswer { try Repo.store.decode(BoundaryAnswer.self, name) }

    func testTheEnginesHoldWithItsViewIsHeldNeverFailed() throws {
        let a = try capture("nf-hold-before-week1")
        XCTAssertTrue(a.ok)
        XCTAssertEqual(a.status?.raw, "HOLD")
        XCTAssertEqual(a.view?.state, .needsInput, "the record keeps the hold as an open question")
        XCTAssertEqual(a.recorded ?? [], [], "nothing recorded")
        XCTAssertEqual(NotFeeling100ViewModel.outcome(a), .held)
        XCTAssertEqual(NotFeeling100ViewModel.outcome(try Safety.answer(#"{"ok":true,"status":"HOLD"}"#)), .failed("HOLD"),
                       "HOLD without a view and no hold held: no plan state to show, fails closed")
    }

    /// Before week 1 the engine gives a red flag no clinical route either (HOLD, no guidance, plan not BLOCKED): the app shows that answer
    /// as it is, never a route the engine did not give and never "plan kept" (reported on #160; CoachingCore frozen).
    func testARedFlagBeforeWeek1IsTheEnginesHoldNotAKeptPlan() throws {
        let a = try capture("nf-hold-before-week1-chest")
        XCTAssertEqual(a.status?.raw, "HOLD")
        XCTAssertNil(a.clinicalGuidance, "the engine gave no clinical route")
        XCTAssertEqual(NotFeeling100ViewModel.outcome(a), .held)
        XCTAssertNotEqual(NotFeeling100ViewModel.outcome(a), .kept)
    }

    /// The clinical route is read first: a HOLD whose plan view is BLOCKED (the real engine's urgent-hold view, `plan-blocked-urgent`) is
    /// the clinical state at the hold's level, never `held` (defensive: the mapping order, not an engine scenario).
    func testAHoldOverABlockedPlanIsTheClinicalRoute() throws {
        var hold = try Repo.store.object("nf-hold-before-week1")
        hold["view"] = try Repo.store.object("plan-blocked-urgent")["view"]
        let a = try JSONDecoder().decode(BoundaryAnswer.self, from: JSONSerialization.data(withJSONObject: hold))
        XCTAssertEqual(NotFeeling100ViewModel.outcome(a), .blocked(.urgentCare))
    }

    func testTheFlowShowsTheHoldAndSendsOnce() async throws {
        let w = ScriptedSubmitWriter(try capture("nf-hold-before-week1"))
        let vm = NotFeeling100ViewModel(reader: Safety.reader(), writer: w, planToday: { "2026-11-22" }, holdGuidance: { nil })
        vm.eligibility = .testNoneApplies
        await vm.choose(.minorDiscomfort)
        for s in try Safety.set("MINOR_DISCOMFORT").warningSigns { vm.answers[s] = false }
        await vm.send()
        XCTAssertEqual(vm.phase, .outcome(.held))
        await vm.send()
        XCTAssertEqual(try Safety.submits(w.journal).count, 1, "an answer is never sent again")
    }

    /// QRE #165 P2: a HOLD without a view while the app holds a clinical hold keeps that hold at its level (never `held`, never lower).
    func testAHoldWithoutAViewKeepsTheStandingClinicalHold() throws {
        let bare = try Safety.answer(#"{"ok":true,"status":"HOLD"}"#)
        XCTAssertEqual(NotFeeling100ViewModel.outcome(bare, floor: .urgentCare), .blocked(.urgentCare))
        XCTAssertEqual(NotFeeling100ViewModel.outcome(bare, floor: .professionalAssessment), .blocked(.professionalAssessment))
        var noView = try Repo.store.object("nf-hold-before-week1"); noView["view"] = nil
        let a = try JSONDecoder().decode(BoundaryAnswer.self, from: JSONSerialization.data(withJSONObject: noView))
        XCTAssertEqual(NotFeeling100ViewModel.outcome(a, floor: .urgentCare), .blocked(.urgentCare), "the real HOLD capture, view dropped")
        XCTAssertEqual(NotFeeling100ViewModel.outcome(a), .failed("HOLD"))
    }

    func testAnUnknownStatusStillFailsClosed() throws {
        XCTAssertEqual(NotFeeling100ViewModel.outcome(try Safety.answer(#"{"ok":true,"status":"SOMETHING_NEW"}"#)), .failed("SOMETHING_NEW"))
        XCTAssertEqual(NotFeeling100ViewModel.outcome(try Safety.answer(#"{"ok":false,"error":{"code":"BUSY"}}"#)), .failed("BUSY"))
    }
}
