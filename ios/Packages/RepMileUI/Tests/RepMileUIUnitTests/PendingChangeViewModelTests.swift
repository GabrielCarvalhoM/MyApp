import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #163 I12 (Figma 20 `575:1671`): the change waiting on Hoje, before and after from the real engine's pending plan, and its two answers.
@MainActor
final class PendingChangeViewModelTests: XCTestCase {
    private func snapshot(_ name: String) throws -> PresentationSnapshot { try Repo.store.decode(PresentationSnapshot.self, name) }

    /// The engine's proposal (`actions-B1b-presentation-pending`, today 17 Nov): Tuesday's easy run becomes the long run and Sunday's long
    /// run leaves the plan. Exactly those two rows, from the engine's two plans; nothing else differs.
    func testTheRowsAreWhereThePendingPlanDiffers() throws {
        let c = PendingChangeViewModel.changes(try snapshot("actions-B1b-presentation-pending"), today: "2026-11-17")
        XCTAssertEqual(c.map(\.id), ["w0-run-d1", "w0-run-d6"])
        XCTAssertEqual(c[0].before, .init(title: L.t("family.EASY"), minutes: 40, date: "2026-11-17"))
        XCTAssertEqual(c[0].after, .init(title: L.t("family.LONG"), minutes: 80, date: "2026-11-17"))
        XCTAssertEqual(c[1].before?.title, L.t("family.LONG"))
        XCTAssertNil(c[1].after, "taken out of the plan by the proposal")
    }

    func testNoPendingPlanNoRows() throws {
        XCTAssertEqual(PendingChangeViewModel.changes(try snapshot("12-presentation-after-w0"), today: "2026-11-17"), [])
        XCTAssertEqual(PendingChangeViewModel.changes(nil, today: "2026-11-17"), [])
    }

    func testAcceptSendsTheDecisionOnceAndRereads() async throws {
        let w = UnavailableDayViewModelTests.SlowAcceptWriter()
        var reloads = 0
        let vm = PendingChangeViewModel(decisionId: "dc_000004", writer: w, reload: { reloads += 1 })
        let changes = PendingChangeViewModel.changes(try snapshot("actions-B1b-presentation-pending"), today: "2026-11-17")
        async let first: Void = vm.accept(changes)
        try await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(vm.phase, .sending(.accept))
        XCTAssertFalse(vm.canKeep, "no other answer while one is in flight")
        await vm.accept(changes)   // a second tap does nothing
        await vm.keep()
        await first
        XCTAssertEqual(vm.phase, .done(.accept))
        XCTAssertEqual(w.base.journal.entries.filter { $0.call == "accept" }.count, 1)
        XCTAssertEqual(w.base.journal.entries.filter { $0.call == "decline" }.count, 0)
        XCTAssertEqual(reloads, 1)
    }

    func testNothingVisibleIsNeverAccepted() async {
        let w = FixtureCoachingWriter(store: Repo.store)
        let vm = PendingChangeViewModel(decisionId: "dc_000004", writer: w, reload: {})
        XCTAssertFalse(vm.canAccept([]))
        await vm.accept([])
        XCTAssertEqual(vm.phase, .idle)
        XCTAssertTrue(w.journal.entries.isEmpty)
        XCTAssertTrue(vm.canKeep, "keeping the plan needs no visible row")
    }

    func testKeepDeclinesAndAFailureIsShownNotReread() async {
        let w = FixtureCoachingWriter(store: Repo.store)   // the fixture writer answers decline as unavailable
        var reloads = 0
        let vm = PendingChangeViewModel(decisionId: "dc_000004", writer: w, reload: { reloads += 1 })
        await vm.keep()
        XCTAssertEqual(w.journal.entries.filter { $0.call == "decline" }.count, 1)
        guard case .failed = vm.phase else { return XCTFail("\(vm.phase)") }
        XCTAssertEqual(reloads, 0)
        // QRE #167 P2: a failure is not terminal: both answers are offered again and a second tap sends again.
        XCTAssertTrue(vm.canKeep)
        XCTAssertTrue(vm.canAccept(PendingChangeViewModel.changes(try? Repo.store.decode(PresentationSnapshot.self, "actions-B1b-presentation-pending"), today: "2026-11-17")))
        await vm.keep()
        XCTAssertEqual(w.journal.entries.filter { $0.call == "decline" }.count, 2, "the retry is sent")
    }

    /// QRE #167 P2: a stale version re-reads the plan, and the retry that follows is answered.
    func testAStaleVersionRereadsAndTheRetryIsKept() async {
        let w = StaleOnceWriter()
        var reloads = 0
        let vm = PendingChangeViewModel(decisionId: "dc_000004", writer: w, reload: { reloads += 1 })
        await vm.keep()
        XCTAssertEqual(vm.phase, .failed(PendingChangeViewModel.staleCode))
        XCTAssertEqual(reloads, 1, "the plan is read again after a stale version")
        await vm.keep()
        XCTAssertEqual(vm.phase, .done(.keep))
        XCTAssertEqual(w.declines, 2)
        XCTAssertEqual(reloads, 2)
    }

    func testOutcomeMapping() throws {
        let ok = try Repo.store.decode(BoundaryAnswer.self, "actions-B2-accept-unavailable")
        XCTAssertEqual(PendingChangeViewModel.phase(after: ok, choice: .keep), .done(.keep))
        XCTAssertEqual(PendingChangeViewModel.failureKey("CONFLICT_STALE_VERSION"), "state.stale.body")
    }

    /// Hoje while the change waits: the panels say they show the plan in force (`575:1818`, `575:1827`), with no time of day.
    func testTodayLabelsThePlanInForce() throws {
        let plan = try Repo.store.decode(PlanView.self, "actions-A2b-plan-after-substitution", at: "view")
        XCTAssertEqual(plan.state, .pendingConfirmation)
        let c = TodayContent.build(plan: plan, logged: nil, presentation: nil, weekPlan: nil, holdLayout: true) { _ in .startable }
        XCTAssertEqual(c.weekLabel, L.t("today.week.label.inForce"))
        XCTAssertEqual(c.summary, L.t("today.week.summary.inForce"))
    }
}

/** `decline` answers a stale version once, then the fixture's kept answer. Everything else is the fixture writer. */
final class StaleOnceWriter: CoachingWriting {
    let base = FixtureCoachingWriter(store: Repo.store)
    private(set) var declines = 0
    static let stale: BoundaryAnswer = try! JSONDecoder().decode(BoundaryAnswer.self, from: Data(#"{"ok":false,"error":{"code":"CONFLICT_STALE_VERSION"},"state":"OPERATIONAL_ERROR"}"#.utf8))
    func decline(decisionId: String) async -> WriteOutcome {
        declines += 1
        return declines == 1 ? WriteOutcome(answer: Self.stale, kept: [], notKept: []) : await base.accept(decisionId: decisionId)
    }
    func submit(_ review: ReviewRequest) async -> WriteOutcome { await base.submit(review) }
    func accept(decisionId: String) async -> WriteOutcome { await base.accept(decisionId: decisionId) }
    func onboard(_ answers: OnboardingAnswers, consents: Consents) async -> WriteOutcome { await base.onboard(answers, consents: consents) }
    func restart(_ answers: OnboardingAnswers) async -> WriteOutcome { await base.restart(answers) }
    func setHeartRateProfile(_ profile: HeartRateProfileRequest) async -> Result<HeartRateProfileAnswer, BoundaryError> { await base.setHeartRateProfile(profile) }
    func eraseHeartRateProfile() async -> Result<HeartRateProfileAnswer, BoundaryError> { await base.eraseHeartRateProfile() }
    func setConsent(_ purpose: ConsentPurpose, granted: Bool) async -> WriteOutcome { await base.setConsent(purpose, granted: granted) }
    func eraseHealthFacts(eventIds: [String]) async -> WriteOutcome { await base.eraseHealthFacts(eventIds: eventIds) }
    func eraseAccount() async -> WriteOutcome { await base.eraseAccount() }
    func acknowledgeRecordLoss() async -> WriteOutcome { await base.acknowledgeRecordLoss() }
}
