import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #208 (Founder, 02/12): Progresso (`728:68`, `729:478`, `730:748`) and Plano › Mês (`596:1403`) always show their cards, with the record's
/// value (a real zero included) or an empty state that names the milestone. Every input is a real engine capture; nothing is estimated.
final class ProgressEmptyCardsTests: XCTestCase {
    private func logged(_ name: String) -> LoggedEntries { try! Repo.store.decode(LoggedEntries.self, name) }
    private func readings(_ name: String) -> Readings? { try! Repo.store.decode(PresentationSnapshot.self, name).readings }

    /// `i178-today-*`: the plan starts today (Tuesday 1 Dec), week 1 of 12 holds 7 sessions, the record holds nothing.
    private let w1Plan = try! Repo.store.decode(PlanView.self, "i178-today-plan", at: "view")
    private let w1Weeks = try! Repo.store.decode([Week].self, "i178-today-sessions", at: "weeks")
    private let w1WeekPlan = try! Repo.store.decode(WeekPlanProjection.self, "i178-today-week-plan")
    /// `03-sessions`: 12 weeks from Monday 16 Nov, the 10K on 7 Feb.
    private let weeks = try! Repo.store.decode([Week].self, "03-sessions", at: "weeks")
    private let weekPlan = try! Repo.store.decode(WeekPlanProjection.self, "P-week-plan")

    private func digest(_ w: [Week], _ l: LoggedEntries, _ wp: WeekPlanProjection, today: String, current: Int?) -> ProgressDigest {
        ProgressDigest(weeks: w, logged: l, weekPlan: wp, today: today, currentIndex: current, totalWeeks: 12)
    }

    // MARK: week 1, nothing done

    func testWeekOneWithNothingDoneShowsRealZerosAndEmptyStates() throws {
        let l = logged("i178-today-logged")
        XCTAssertTrue(l.entries.isEmpty)
        let d = digest(w1Weeks, l, w1WeekPlan, today: w1Plan.today, current: w1Plan.weekIndex)
        XCTAssertEqual(d.planCount(paused: false), .week(planned: 7), "nothing is due yet: 0 of the week's 7 planned sessions, never '0 de 0'")
        let c = try XCTUnwrap(d.current)
        XCTAssertEqual(ProgressDigest.weekCount(c, paused: false), .week(planned: 7))
        XCTAssertEqual(d.runMinutes, 0)
        XCTAssertEqual(d.strengthSessions, 0)

        let s = ProgressCardStates(digest: d, weeks: w1Weeks, entries: l.entries, readings: readings("i178-today-presentation"), paused: false)
        XCTAssertEqual(s.loads, .empty(ProgressCardStates.emptyLoads))
        XCTAssertEqual(s.split, .empty(ProgressCardStates.emptySplit), "no closed week yet")
        // The engine sends the planned sets for week 1 and none executed: a real zero against the planned bars.
        guard case .value(let e) = s.exposure else { return XCTFail("planned sets are a value") }
        XCTAssertFalse(e.planned.isEmpty)
        XCTAssertEqual(e.exposure.executed?.byPrimaryMuscle ?? [:], [:])
        // The intake's race result: the estimates and the result the athlete ran are the engine's own.
        guard case .value = s.estimates, case .value(let r) = s.results else { return XCTFail("the engine's calibration is a value") }
        XCTAssertEqual(r.count, 1)
        XCTAssertNotNil(s.capacity?.estimate)
    }

    func testTheMonthCardIsThereOnTheFirstDayWithTheWeeksZero() throws {
        let m = PlanMonthModel(weeks: w1Weeks, today: w1Plan.today, weekPlan: w1WeekPlan.weeks, offset: 0)
        let n = PlanMonthNotes(weeks: w1Weeks, weekPlan: w1WeekPlan.weeks, logged: logged("i178-today-logged"), today: w1Plan.today,
                               currentIndex: w1Plan.weekIndex, isInMonth: m.isInMonth)
        let card = try XCTUnwrap(n.card, "#208: the card is always there")
        XCTAssertEqual(card.label, "Nesta semana", "Visual #213 P2: not 'No plano até hoje' over the week's count")
        XCTAssertEqual(card.title, "0 feitas de 7 previstas")
        let body = try XCTUnwrap(card.body)
        XCTAssertTrue(body.hasSuffix(", hoje."), body)
        XCTAssertFalse(body.contains("Nenhuma sessão ficou por fazer"), "nothing due is never 'nothing left'")
        XCTAssertFalse(body.contains("min previstos"), "no minutes are due yet")
    }

    // MARK: one session done, a past week

    func testOneSessionDoneCountsWhatIsDue() {
        let l = logged("P-logged-two-voices")
        let d = digest(weeks, l, weekPlan, today: "2026-11-18", current: 0)
        XCTAssertEqual(d.planCount(paused: false), .due(done: 1, of: 1))
        XCTAssertEqual(ProgressDigest.weekCount(d.current!, paused: false), .due(done: 1, of: 1))
        let m = PlanMonthModel(weeks: weeks, today: "2026-11-18", weekPlan: weekPlan.weeks, offset: 0)
        let n = PlanMonthNotes(weeks: weeks, weekPlan: weekPlan.weeks, logged: l, today: "2026-11-18", currentIndex: 0, isInMonth: m.isInMonth)
        XCTAssertEqual(n.card?.title, "1 de 1 sessões feitas")
        XCTAssertEqual(ProgressCardStates(digest: d, weeks: weeks, entries: l.entries, readings: nil, paused: false).split, .empty(ProgressCardStates.emptySplit))
    }

    func testAPastWeekFillsTheSplitAndTheLoads() {
        let l = logged("P-logged-final")
        let d = digest(weeks, l, weekPlan, today: "2026-11-28", current: 1)
        guard case .due(let done, let due) = d.planCount(paused: false) else { return XCTFail("sessions are due") }
        XCTAssertGreaterThan(due, 0)
        XCTAssertLessThanOrEqual(done, due)
        let s = ProgressCardStates(digest: d, weeks: weeks, entries: l.entries, readings: readings("12-presentation-after-w0"), paused: false)
        XCTAssertEqual(s.split, d.timeSplit.map(CardState.value))
        guard case .value(let loads) = s.loads else { return XCTFail("strength was logged with a load") }
        XCTAssertEqual(loads, LoadProgress.from(l.entries))
    }

    // MARK: fail closed

    func testNoReadingIsANeutralEmptyStateNeverAMilestone() {
        // QRE #213 P2: with no reading no milestone can be named; the run cards promise nothing.
        let d = digest(weeks, logged("P-logged-after-w0"), weekPlan, today: "2026-11-22", current: 0)
        let s = ProgressCardStates(digest: d, weeks: weeks, entries: [], readings: nil, paused: false)
        XCTAssertEqual(s.capacity?.kind, "10K", "the plan's race names the card")
        XCTAssertNil(s.capacity?.estimate, "no reading: no range")
        XCTAssertEqual(s.capacity?.emptyKey, ProgressCardStates.emptyNeutral)
        XCTAssertEqual(s.estimates, .empty(ProgressCardStates.emptyNeutral))
        XCTAssertEqual(s.results, .empty(ProgressCardStates.emptyNeutral))
        XCTAssertEqual(s.exposure, .empty(ProgressCardStates.emptyExposure))
        XCTAssertEqual(s.loads, .empty(ProgressCardStates.emptyLoads))
    }

    func testRunningNotProgrammedSaysRunIsNotInThePlan() {
        // `Captures/i208-strength-only-*` (real engine, capture-engine.mjs §11): run calibration NOT_APPLICABLE, RUNNING_NOT_PROGRAMMED.
        let w = try! Repo.store.decode([Week].self, "i208-strength-only-sessions", at: "weeks")
        let r = readings("i208-strength-only-presentation")
        XCTAssertEqual(r?.runCalibration?.status.raw, "NOT_APPLICABLE")
        let l = logged("i208-strength-only-logged")
        let wp = try! Repo.store.decode(WeekPlanProjection.self, "i208-strength-only-week-plan")
        let s = ProgressCardStates(digest: digest(w, l, wp, today: "2026-12-01", current: 0), weeks: w, entries: l.entries, readings: r, paused: false)
        XCTAssertNil(s.capacity, "no race, no run: no capacity card")
        XCTAssertEqual(s.estimates, .empty(ProgressCardStates.emptyNoRun))
        XCTAssertEqual(s.results, .empty(ProgressCardStates.emptyNoRun))
        XCTAssertEqual(L.t(ProgressCardStates.emptyNoRun), "A corrida não está no seu plano.")
    }

    // MARK: hold and gate (QRE #213 P1, P2)

    /// `Captures/plan-blocked-urgent` (real engine): week 1 under a clinical hold, every session not executable.
    private var held: PlanView { try! Repo.store.decode(PlanView.self, "plan-blocked-urgent", at: "view") }

    func testAHoldPausesTheCountWithNoNumberAndNeutralEmptyStates() throws {
        let h = held
        XCTAssertNotNil(h.hold)
        let w = [try XCTUnwrap(h.week)]
        let l = logged("i178-today-logged")                                    // an empty record, as the engine answers it
        let d = digest(w, l, w1WeekPlan, today: h.today, current: h.weekIndex)
        XCTAssertEqual(d.planCount(paused: true), .paused)
        XCTAssertEqual(d.planCount(paused: false), .notStarted, "sessions the hold forbids are never counted as planned")
        XCTAssertEqual(ProgressDigest.weekCount(try XCTUnwrap(d.current), paused: true), .paused)
        let s = ProgressCardStates(digest: d, weeks: w, entries: l.entries, readings: readings("17b-presentation-blocked"), paused: true)
        XCTAssertEqual(s.exposure, .empty(ProgressCardStates.emptyNeutral), "QRE P3-3: no milestone under a hold")
        XCTAssertEqual(s.loads, .empty(ProgressCardStates.emptyNeutral))
        XCTAssertEqual(s.split, .empty(ProgressCardStates.emptyNeutral))
        let m = PlanMonthModel(weeks: w, today: h.today, weekPlan: [], offset: 0)
        let n = PlanMonthNotes(weeks: w, weekPlan: [], logged: l, today: h.today, currentIndex: h.weekIndex, isInMonth: m.isInMonth, paused: true)
        XCTAssertEqual(n.card?.title, "Contagem em pausa.")
        XCTAssertNil(n.card?.body, "paused alone (no gate flag): no 'Próxima', no minutes")
    }

    /// QRE #213 R2 P1: from the hold's second day sessions are due, and paused still wins in both screens (no "0 de 2", no minutes).
    func testAHoldKeepsTheCountPausedOnceSessionsAreDue() throws {
        let h = held, today = "2026-11-19"
        let w = [try XCTUnwrap(h.week)]
        let l = logged("i178-today-logged")
        let d = digest(w, l, w1WeekPlan, today: today, current: h.weekIndex)
        XCTAssertGreaterThan(d.due, 0, "Tuesday and Wednesday are behind")
        XCTAssertEqual(d.planCount(paused: true), .paused)
        XCTAssertEqual(ProgressDigest.weekCount(try XCTUnwrap(d.current), paused: true), .paused)
        let m = PlanMonthModel(weeks: w, today: today, weekPlan: [], offset: 0)
        let n = PlanMonthNotes(weeks: w, weekPlan: [], logged: l, today: today, currentIndex: h.weekIndex, isInMonth: m.isInMonth, paused: true)
        XCTAssertEqual(n.card?.title, "Contagem em pausa.")
        XCTAssertNil(n.card?.body, "no minutes of the sessions the hold withholds")
    }

    /// QRE #213 R2 P2: weeks not read are no evidence of a plan without running: neutral, never "not in your plan".
    func testUnreadWeeksAreNeutralNotAPlanWithoutRunning() {
        let d = ProgressDigest(weeks: [], logged: nil, weekPlan: nil, today: nil, currentIndex: nil, totalWeeks: nil)
        let s = ProgressCardStates(digest: d, weeks: [], entries: [], readings: nil, paused: false)
        XCTAssertNil(s.capacity)
        XCTAssertEqual(s.estimates, .empty(ProgressCardStates.emptyNeutral))
        XCTAssertEqual(s.results, .empty(ProgressCardStates.emptyNeutral))
        let strength = try! Repo.store.decode([Week].self, "i208-strength-only-sessions", at: "weeks")
        let paused = ProgressCardStates(digest: d, weeks: strength, entries: [], readings: readings("i208-strength-only-presentation"), paused: true)
        XCTAssertEqual(paused.estimates, .empty(ProgressCardStates.emptyNeutral), "paused: neutral, whatever the plan")
    }

    /// QRE #213 R2 P3-2: the screens' `paused` is `AppModel.countPaused`, the run-safety gate (hold, block, outside scope, screen required).
    @MainActor
    func testCountPausedIsTheRunSafetyGate() async {
        func loaded(_ scenario: Scenario) async -> AppModel {
            let m = AppModel(reader: FixtureCoachingReader(scenario: scenario, store: Repo.store), writer: FixtureCoachingWriter(store: Repo.store),
                             health: FixtureHealthIngestStatus(queued: 0), athleteName: "Teste")
            await m.load()
            return m
        }
        for (scenario, paused) in [(Scenario.today, false), (.blocked, true), (.screenRequired, true), (.restartOutsideScope, true), (.clockUntrusted, false)] {
            let m = await loaded(scenario)
            XCTAssertEqual(m.countPaused, paused, scenario.id)
        }
        let clock = await loaded(.clockUntrusted)
        XCTAssertNotNil(clock.globalGate, "a clock gate drops 'Próxima' (gated) without pausing the count")
    }

    func testAHostGateDropsTheNextSession() {
        let m = PlanMonthModel(weeks: w1Weeks, today: w1Plan.today, weekPlan: w1WeekPlan.weeks, offset: 0)
        let n = PlanMonthNotes(weeks: w1Weeks, weekPlan: w1WeekPlan.weeks, logged: logged("i178-today-logged"), today: w1Plan.today,
                               currentIndex: w1Plan.weekIndex, isInMonth: m.isInMonth, gated: true)
        XCTAssertEqual(n.card?.title, "0 feitas de 7 previstas", "a clock or screen gate does not pause the count")
        XCTAssertNil(n.card?.body, "QRE #213 P2: no 'Próxima' while the host stops every start")
    }

    /// QRE #213 P3-1: Progresso and Mês count by one rule (`PlanCount.make`), on the same captures.
    func testProgressAndMonthCountAlike() {
        let l = logged("i178-today-logged")
        let d = digest(w1Weeks, l, w1WeekPlan, today: w1Plan.today, current: w1Plan.weekIndex)
        let m = PlanMonthModel(weeks: w1Weeks, today: w1Plan.today, weekPlan: w1WeekPlan.weeks, offset: 0)
        let n = PlanMonthNotes(weeks: w1Weeks, weekPlan: w1WeekPlan.weeks, logged: l, today: w1Plan.today, currentIndex: 0, isInMonth: m.isInMonth)
        guard case .week(let planned) = d.planCount(paused: false) else { return XCTFail("week 1") }
        XCTAssertEqual(n.card?.title, L.f("plan.month.toDate.title.week", "0", "\(planned)"))
        let two = logged("P-logged-two-voices")
        let d2 = digest(weeks, two, weekPlan, today: "2026-11-18", current: 0)
        let m2 = PlanMonthModel(weeks: weeks, today: "2026-11-18", weekPlan: weekPlan.weeks, offset: 0)
        let n2 = PlanMonthNotes(weeks: weeks, weekPlan: weekPlan.weeks, logged: two, today: "2026-11-18", currentIndex: 0, isInMonth: m2.isInMonth)
        guard case .due(let done, let due) = d2.planCount(paused: false) else { return XCTFail("one due") }
        XCTAssertEqual(n2.card?.title, L.f("plan.month.toDate.title", "\(done)", "\(due)"))
    }

    func testAPlanWithoutARaceHasNoCapacityCard() {
        let noRace = Array(weeks.prefix(3))                                  // the race is in week 12
        XCTAssertFalse(noRace.flatMap(\.sessions).contains { $0.role.raw == "RACE" })
        let d = digest(noRace, logged("P-logged-after-w0"), weekPlan, today: "2026-11-22", current: 0)
        XCTAssertNil(ProgressCardStates(digest: d, weeks: noRace, entries: [], readings: nil, paused: false).capacity, "goal-dependent: absent until #173")
    }

    func testBeforeThePlansFirstSessionTheCountHasNotStarted() {
        let thu = try! Repo.store.decode([Week].self, "i178-thu-sessions", at: "weeks")
        let m = PlanMonthModel(weeks: thu, today: "2026-12-01", weekPlan: [], offset: 0)
        let n = PlanMonthNotes(weeks: thu, weekPlan: [], logged: logged("i178-thu-logged"), today: "2026-12-01", currentIndex: nil, isInMonth: m.isInMonth)
        XCTAssertEqual(n.card?.title, "A contagem começa na primeira sessão do plano.")
        let d = digest(thu, logged("i178-thu-logged"), w1WeekPlan, today: "2026-12-01", current: nil)
        XCTAssertEqual(d.planCount(paused: false), .notStarted)
    }

    func testEveryEmptyStateHasItsCopy() {
        for k in [ProgressCardStates.emptyCapacity, ProgressCardStates.emptyEstimates, ProgressCardStates.emptyResults, ProgressCardStates.emptyLoads,
                  ProgressCardStates.emptyExposure, ProgressCardStates.emptySplit, "progress.summary.plan.week", "progress.summary.plan.notStarted",
                  "progress.constancy.none", "plan.month.toDate.notStarted", ProgressCardStates.emptyNeutral, ProgressCardStates.emptyNoRun,
                  "progress.summary.plan.paused", "progress.constancy.paused", "plan.month.toDate.paused", "plan.month.toDate.label.week"] {
            XCTAssertNotEqual(L.t(k), k, k)
            XCTAssertFalse(L.t(k).contains(where: \.isNumber), "\(k): an empty state never carries a number")
        }
    }
}
