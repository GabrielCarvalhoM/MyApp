import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #175 A (Founder, 01/12) with the start chosen on 11b (#178), replaying the real engine's plans (`Captures/i178-*`): Hoje names the plan's
/// real first day, nothing of the plan starts before it, a plan that starts today shows today's training as usual, and the load error never
/// claims a connection or server failure (the app runs on the iPhone).
@MainActor
final class TodayPlanStartTests: XCTestCase {
    private func plan(_ name: String) throws -> PlanView { try Repo.store.decode(PlanView.self, name, at: "view") }
    private func build(_ p: PlanView) -> TodayContent {
        TodayContent.build(plan: p, logged: nil, presentation: nil, weekPlan: nil, holdLayout: true) { Scenario.startThursday.startability(of: $0) }
    }

    func testBeforeTheStartHojeNamesTheRealFirstDay() throws {
        let p = try plan("i178-thu-plan")   // today Tuesday 1 Dec, the plan starts Thursday 3 Dec (picked on 11b)
        XCTAssertEqual(PlanStart.notStarted(p), "2026-12-03")
        let c = build(p)
        XCTAssertEqual(c.heroLead, L.f("today.hero.beforeStart", "quinta, 3 dez"))
        XCTAssertFalse(c.heroLead.contains("segunda"), "never the Monday it used to assume")
        XCTAssertEqual(c.header, L.f("today.header.beforeStart", Fmt.longDay("2026-12-01")))
        XCTAssertNil(c.next, "nothing to start today")
        XCTAssertNil(c.startability)
        XCTAssertFalse(c.days.contains { $0.marks.contains { $0.status == .next } }, "no session is offered as the next one")
        XCTAssertEqual(c.focusAction?.session.date, "2026-12-03", "the first training day can be looked at, never started")
    }

    func testTheEveOfAPlanStartingTomorrowSaysTomorrow() {
        XCTAssertEqual(PlanStart.sentence(start: "2026-12-02", today: "2026-12-01"), L.t("today.hero.beforeStart.tomorrow"))
        XCTAssertEqual(PlanStart.sentence(start: "2027-01-01", today: "2026-12-31"), L.t("today.hero.beforeStart.tomorrow"), "year turn")
        XCTAssertNotEqual(L.t("today.hero.beforeStart.tomorrow"), "today.hero.beforeStart.tomorrow")
    }

    /// The first day of the plan can be a rest day: the lead names the plan's start and the first session names its own day.
    func testAStartOnARestDayNamesTheFirstSessionsDay() throws {
        let p = try plan("i178-thu-plan")
        let first = TodayContent.Day(date: "2026-12-05", isToday: false, marks: build(p).days.first { $0.date == "2026-12-05" }!.marks)
        let (lead, rest) = TodayContent.eveHero(start: "2026-12-04", first: first, today: "2026-12-01")
        XCTAssertEqual(lead, PlanStart.sentence(start: "2026-12-04", today: "2026-12-01"))
        XCTAssertEqual(rest, L.f("today.hero.beforeStart.first", first.marks[0].title.lowercased(with: Fmt.locale), Fmt.weekdayName("2026-12-05")))
        XCTAssertEqual(TodayContent.eveHero(start: "2026-12-04", first: nil, today: "2026-12-01").rest, "", "nothing invented without a session")
    }

    func testAPlanStartingTodayShowsTodaysTrainingNormally() throws {
        let p = try plan("i178-today-plan")   // "Hoje" chosen on Tuesday 1 Dec
        XCTAssertNil(PlanStart.notStarted(p))
        let c = build(p)
        XCTAssertEqual(c.header, L.f("today.header", Fmt.longDay("2026-12-01"), "1", "\(p.weeks)"))
        XCTAssertEqual(c.next?.session.date, "2026-12-01")
        XCTAssertEqual(c.startability, .startable)
        XCTAssertEqual(c.heroLead, L.t("today.hero.one"))
        XCTAssertEqual(c.days.first?.date, "2026-12-01", "week 1 runs from the chosen day")
    }

    func testTheLoadErrorNeverBlamesAConnectionOrAServer() {
        for key in ["loadError.body", "loadError.cause"] {
            for loc in ["pt-BR", "en", "es"] {
                guard let path = L.bundle.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: loc),
                      let table = NSDictionary(contentsOfFile: path) as? [String: String], let text = table[key]?.lowercased() else { return XCTFail("\(loc) \(key)") }
                for word in ["conexão", "servidor", "connection", "server", "conexión", "servidor"] { XCTAssertFalse(text.contains(word), "\(loc) \(key): \(text)") }
                XCTAssertTrue(text.contains("iphone"), "\(loc) \(key): says it happened on this iPhone")
            }
        }
    }

    // MARK: #175 A — a "Não estou 100%" the engine held before week 1 (`Captures/nf-hold-before-week1*`, real engine)

    /// Not saved (`1791:7728`) with the plan's first day read at the answer; "nenhum sinal" only with no warning at all (QRE #187 P1-1).
    func testAHoldBeforeTheStartIsNotSavedAndNoSignNeedsAFullCleanScreen() async throws {
        let w = ScriptedSubmitWriter(try Repo.store.decode(BoundaryAnswer.self, "nf-hold-before-week1"))
        var start: String? = "2026-11-16"
        let vm = NotFeeling100ViewModel(reader: Safety.reader(), writer: w, planToday: { "2026-11-14" }, holdGuidance: { nil }, planStart: { start })
        vm.eligibility = .testNoneApplies
        await vm.choose(.minorDiscomfort)
        for s in try Safety.set("MINOR_DISCOMFORT").warningSigns { vm.answers[s] = false }
        await vm.send()
        XCTAssertEqual(vm.phase, .outcome(.held))
        XCTAssertEqual(vm.heldBeforeStart, "2026-11-16")
        XCTAssertTrue(vm.noWarningAnswered)
        start = nil
        XCTAssertEqual(vm.heldBeforeStart, "2026-11-16", "read at the answer, not later")
        for flag in [\EligibilityScreen.injury, \.pain, \.clinicalConcern, \.persistentPain, \.illness, \.functionalLimitation] {
            var e = EligibilityScreen.testNoneApplies; e[keyPath: flag] = true
            vm.eligibility = e
            XCTAssertFalse(vm.noWarningAnswered, "a screen flag \"sim\" is never \"nenhum sinal\"")
        }
        var unanswered = EligibilityScreen.testNoneApplies; unanswered.injury = nil
        vm.eligibility = unanswered
        XCTAssertFalse(vm.noWarningAnswered, "an unanswered flag is not \"não\" (nil ≠ false)")
        var unconfirmed = EligibilityScreen.testNoneApplies; unconfirmed.status = nil
        vm.eligibility = unconfirmed
        XCTAssertFalse(vm.noWarningAnswered, "the nonclinical statement must be confirmed")
    }

    /// After the start the engine's HOLD keeps #160's reading (the not-saved screen is for before the start only, QRE #187 P3-1).
    func testAHoldAfterTheStartIsNotTheNotSavedScreen() async throws {
        let w = ScriptedSubmitWriter(try Repo.store.decode(BoundaryAnswer.self, "nf-hold-before-week1"))
        let vm = NotFeeling100ViewModel(reader: Safety.reader(), writer: w, planToday: { "2026-11-22" }, holdGuidance: { nil }, planStart: { nil })
        vm.eligibility = .testNoneApplies
        await vm.choose(.minorDiscomfort)
        for s in try Safety.set("MINOR_DISCOMFORT").warningSigns { vm.answers[s] = false }
        await vm.send()
        XCTAssertEqual(vm.phase, .outcome(.held))
        XCTAssertNil(vm.heldBeforeStart)
    }

    /// QRE #187 P1-2: the safety path before the start stays closed until #161 is integrated.
    func testThePreStartSafetyGateIsClosed() {
        XCTAssertFalse(PreStartSafetyGate.enabled)
    }

    /// QRE #187 P2-A: the one rule every route reads ("Algo mudou?" row and banners, the sheet's "Não estou 100%", the shell's sheets).
    func testChangesOpenBeforeTheStartOnlyThroughTheGate() throws {
        let before = try plan("i178-thu-plan"), started = try plan("i178-today-plan")
        XCTAssertFalse(PlanStart.changesOpen(before, gateOpen: false), "before the start, gate closed: closed")
        XCTAssertTrue(PlanStart.changesOpen(before, gateOpen: true), "behind the gate (after #161)")
        XCTAssertTrue(PlanStart.changesOpen(started, gateOpen: false), "after the start the gate is not read")
        XCTAssertTrue(PlanStart.changesOpen(nil, gateOpen: false), "no plan read: the start is not known to be ahead (the record gates stand)")
        XCTAssertEqual(PlanStart.changesOpen(before), PreStartSafetyGate.isOpen, "the default reads the gate")
    }

    /// "Falta uma resposta sua" (`598:2601`) never stands for the engine's HOLD: the view it leaves asks nothing.
    func testTheHoldsViewRaisesNoMissingAnswerBanner() throws {
        let a = try Repo.store.decode(BoundaryAnswer.self, "nf-hold-before-week1")
        let view = try XCTUnwrap(a.view)
        XCTAssertEqual(view.state, .needsInput)
        XCTAssertTrue(TodayContent.heldNothingToAnswer(view))
        XCTAssertFalse(TodayContent.banners(plan: view, gate: nil).contains(.state(.needsInput)))
        let asks = try plan("14-setPreferences")   // a real question (eligibility missing): still asked
        XCTAssertFalse(TodayContent.heldNothingToAnswer(asks))
        XCTAssertTrue(TodayContent.banners(plan: asks, gate: nil).contains(.state(.needsInput)))
    }
}
