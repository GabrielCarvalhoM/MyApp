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
        XCTAssertEqual(d.planCount, .week(planned: 7), "nothing is due yet: 0 of the week's 7 planned sessions, never '0 de 0'")
        let c = try XCTUnwrap(d.current)
        XCTAssertEqual(ProgressDigest.weekCount(c)?.done, 0)
        XCTAssertEqual(ProgressDigest.weekCount(c)?.of, 7)
        XCTAssertEqual(d.runMinutes, 0)
        XCTAssertEqual(d.strengthSessions, 0)

        let s = ProgressCardStates(digest: d, weeks: w1Weeks, entries: l.entries, readings: readings("i178-today-presentation"))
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
        XCTAssertEqual(card.label, "No plano até hoje")
        XCTAssertEqual(card.title, "0 de 7 sessões feitas nesta semana")
        let body = try XCTUnwrap(card.body)
        XCTAssertTrue(body.hasSuffix(", hoje."), body)
        XCTAssertFalse(body.contains("Nenhuma sessão ficou por fazer"), "nothing due is never 'nothing left'")
        XCTAssertFalse(body.contains("min previstos"), "no minutes are due yet")
    }

    // MARK: one session done, a past week

    func testOneSessionDoneCountsWhatIsDue() {
        let l = logged("P-logged-two-voices")
        let d = digest(weeks, l, weekPlan, today: "2026-11-18", current: 0)
        XCTAssertEqual(d.planCount, .due(done: 1, of: 1))
        XCTAssertEqual(ProgressDigest.weekCount(d.current!)?.of, 1)
        let m = PlanMonthModel(weeks: weeks, today: "2026-11-18", weekPlan: weekPlan.weeks, offset: 0)
        let n = PlanMonthNotes(weeks: weeks, weekPlan: weekPlan.weeks, logged: l, today: "2026-11-18", currentIndex: 0, isInMonth: m.isInMonth)
        XCTAssertEqual(n.card?.title, "1 de 1 sessões feitas")
        XCTAssertEqual(ProgressCardStates(digest: d, weeks: weeks, entries: l.entries, readings: nil).split, .empty(ProgressCardStates.emptySplit))
    }

    func testAPastWeekFillsTheSplitAndTheLoads() {
        let l = logged("P-logged-final")
        let d = digest(weeks, l, weekPlan, today: "2026-11-28", current: 1)
        guard case .due(let done, let due) = d.planCount else { return XCTFail("sessions are due") }
        XCTAssertGreaterThan(due, 0)
        XCTAssertLessThanOrEqual(done, due)
        let s = ProgressCardStates(digest: d, weeks: weeks, entries: l.entries, readings: readings("12-presentation-after-w0"))
        XCTAssertEqual(s.split, d.timeSplit.map(CardState.value))
        guard case .value(let loads) = s.loads else { return XCTFail("strength was logged with a load") }
        XCTAssertEqual(loads, LoadProgress.from(l.entries))
    }

    // MARK: fail closed

    func testNoReadingIsAnEmptyStateNeverANumber() {
        let d = digest(weeks, logged("P-logged-after-w0"), weekPlan, today: "2026-11-22", current: 0)
        let s = ProgressCardStates(digest: d, weeks: weeks, entries: [], readings: nil)
        XCTAssertEqual(s.capacity?.kind, "10K", "the plan's race names the card")
        XCTAssertNil(s.capacity?.estimate, "no reading: the empty state, no range")
        XCTAssertEqual(s.estimates, .empty(ProgressCardStates.emptyEstimates))
        XCTAssertEqual(s.results, .empty(ProgressCardStates.emptyResults))
        XCTAssertEqual(s.exposure, .empty(ProgressCardStates.emptyExposure))
        XCTAssertEqual(s.loads, .empty(ProgressCardStates.emptyLoads))
    }

    func testAHoldsNotApplicableExposureIsTheEmptyState() {
        let d = digest(weeks, logged("P-logged-after-w0"), weekPlan, today: "2026-11-22", current: 0)
        let s = ProgressCardStates(digest: d, weeks: weeks, entries: [], readings: readings("17b-presentation-blocked"))
        XCTAssertEqual(s.exposure, .empty(ProgressCardStates.emptyExposure))
    }

    func testAPlanWithoutARaceHasNoCapacityCard() {
        let noRace = Array(weeks.prefix(3))                                  // the race is in week 12
        XCTAssertFalse(noRace.flatMap(\.sessions).contains { $0.role.raw == "RACE" })
        let d = digest(noRace, logged("P-logged-after-w0"), weekPlan, today: "2026-11-22", current: 0)
        XCTAssertNil(ProgressCardStates(digest: d, weeks: noRace, entries: [], readings: nil).capacity, "goal-dependent: absent until #173")
    }

    func testBeforeThePlansFirstSessionTheCountHasNotStarted() {
        let thu = try! Repo.store.decode([Week].self, "i178-thu-sessions", at: "weeks")
        let m = PlanMonthModel(weeks: thu, today: "2026-12-01", weekPlan: [], offset: 0)
        let n = PlanMonthNotes(weeks: thu, weekPlan: [], logged: logged("i178-thu-logged"), today: "2026-12-01", currentIndex: nil, isInMonth: m.isInMonth)
        XCTAssertEqual(n.card?.title, "A contagem começa na primeira sessão do plano.")
        let d = digest(thu, logged("i178-thu-logged"), w1WeekPlan, today: "2026-12-01", current: nil)
        XCTAssertEqual(d.planCount, .notStarted)
    }

    func testEveryEmptyStateHasItsCopy() {
        for k in [ProgressCardStates.emptyCapacity, ProgressCardStates.emptyEstimates, ProgressCardStates.emptyResults, ProgressCardStates.emptyLoads,
                  ProgressCardStates.emptyExposure, ProgressCardStates.emptySplit, "progress.summary.plan.week", "progress.summary.plan.notStarted",
                  "progress.constancy.none", "plan.month.toDate.notStarted"] {
            XCTAssertNotEqual(L.t(k), k, k)
            XCTAssertFalse(L.t(k).contains(where: \.isNumber), "\(k): an empty state never carries a number")
        }
    }
}
