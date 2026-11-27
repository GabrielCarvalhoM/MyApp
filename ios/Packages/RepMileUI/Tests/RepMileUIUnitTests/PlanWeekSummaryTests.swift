import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #102 (Figma 30 `509:115`, `592:109`, `592:480`, `592:820`): the Plano week rows and counts, read from the engine's captures. No rule:
/// done and "não feita" come from the record's own rows, "sem registro" from a past day with no row, "Próxima" from the plan's order.
final class PlanWeekSummaryTests: XCTestCase {
    private let plan = try! Repo.store.decode(PlanView.self, "13-plan-w1", at: "view")       // today 2026-11-22 (Sunday), week 0
    private func logged(_ name: String) -> LoggedEntries { try! Repo.store.decode(LoggedEntries.self, name) }
    private var weekPlan: WeekPlanProjection { try! Repo.store.decode(WeekPlanProjection.self, "P-week-plan") }
    private var week: Week { plan.week! }

    private func summary(_ loggedName: String, today: String? = nil, current: Int? = nil) -> WeekSummary {
        WeekSummary(week: week, logged: logged(loggedName), weekPlan: weekPlan.weeks.first { $0.index == week.index },
                    today: today ?? plan.today, currentIndex: current ?? plan.weekIndex)
    }
    private func state(_ s: WeekSummary, _ id: String) -> WeekSummary.RowState? { s.days.flatMap(\.rows).first { $0.session.id == id }?.state }

    func testTheRecordDecidesDoneAndNotDoneAndAbsenceIsOnlyNoRecord() {
        let s = summary("P-logged-after-w0")
        XCTAssertEqual(state(s, "w0-run-d1"), .done)
        XCTAssertEqual(state(s, "w0-run-d3"), .missed, "the athlete's own completed=false row")
        XCTAssertEqual(state(s, "w0-run-d6"), .done)
        XCTAssertEqual(s.doneSessions, 5)
        XCTAssertEqual(s.totalSessions, 6)

        let early = summary("P-logged-two-voices")
        XCTAssertEqual(state(early, "w0-run-d1"), .done)
        XCTAssertEqual(state(early, "w0-run-d3"), .noRecord, "a past day with no record row is 'sem registro', never 'não feita'")
        XCTAssertEqual(state(early, "w0-str-d2"), .noRecord)
        XCTAssertEqual(state(early, "w0-run-d6"), .next, "today's long run is the next session")
        XCTAssertEqual(early.days.flatMap(\.rows).filter { $0.state == .missed }.count, 0, "nothing is read as not done without the athlete's row")
    }

    func testOnlyOneNextAndOnlyInTheCurrentWeek() {
        let s = summary("P-logged-two-voices", today: "2026-11-18")
        XCTAssertEqual(s.days.flatMap(\.rows).filter { $0.state == .next }.map(\.session.id), ["w0-str-d2"])
        let past = summary("P-logged-two-voices", current: 1)
        XCTAssertEqual(past.timing, .past)
        XCTAssertFalse(past.days.flatMap(\.rows).contains { $0.state == .next })
        let ahead = summary("P-logged-two-voices", today: "2026-11-10", current: -1)
        XCTAssertEqual(ahead.timing, .ahead)
        XCTAssertFalse(ahead.days.flatMap(\.rows).contains { $0.state == .next || $0.state == .noRecord }, "a week ahead has nothing past and nothing next")
    }

    func testTodayRunMinutesAreThePlansOwnForTodayInTheCurrentWeekOnly() {
        XCTAssertEqual(summary("P-logged-two-voices").todayRunMinutes, 80, "Sunday's long run, as prescribed")
        XCTAssertNil(summary("P-logged-two-voices", today: "2026-11-20").todayRunMinutes, "Friday: no run planned")
        XCTAssertNil(summary("P-logged-two-voices", current: 1).todayRunMinutes, "not the current week")
    }

    func testStrengthMinutesAndRunSessionCounts() {
        let s = summary("P-logged-after-w0")
        XCTAssertEqual(s.strengthTotal, 2)
        XCTAssertEqual(s.strengthDone, 2)
        XCTAssertEqual(s.strengthPlannedMinutes, 54)
        XCTAssertEqual(s.strengthDoneMinutes, 54)
        XCTAssertEqual(s.runSessions, 4)
        XCTAssertEqual(s.runDone, 3)
        XCTAssertEqual(s.runPlannedMinutes, 200, "the plan's own weekly run volume (weekPlan)")
        XCTAssertEqual(s.runDoneMinutes, 160)
    }

    func testUnplannedSessionsStayOnTheirDayAndNeverCountAsPlanned() {
        let s = summary("P-logged-unplanned")
        let sat = s.days.first { $0.date == "2026-11-21" }!, sun = s.days.first { $0.date == "2026-11-22" }!
        XCTAssertEqual(sat.unplanned.count, 1)
        XCTAssertEqual(sun.unplanned.map { $0.sport?.raw }, ["RUN", "STRENGTH"])
        XCTAssertEqual(s.doneSessions, 1, "only the planned Tuesday run is done; unplanned rows add nothing to the plan's count")
        XCTAssertFalse(sat.isRest)
    }

    func testDetailLinesComeFromThePlanAndTheRecordOnly() {
        let entries = logged("P-logged-after-w0").entries
        let tue = week.sessions.first { $0.id == "w0-run-d1" }!, wed = week.sessions.first { $0.id == "w0-str-d2" }!
        XCTAssertEqual(PlanRowDetail.done(tue, entries.first { $0.sessionId == "w0-run-d1" }!), "40:00 · 7,1 km · esforço 4")
        XCTAssertTrue(PlanRowDetail.done(wed, entries.first { $0.sessionId == "w0-str-d2" }!).hasPrefix("27 min"))
        let unplanned = logged("P-logged-unplanned").entries.first { $0.unplanned && $0.sport?.raw == "RUN" }!
        XCTAssertEqual(PlanRowDetail.unplanned(unplanned), "30:00 · avulsa, fora do plano", "no distance in the record, none shown")
        let planned = PlanRowDetail.planned(wed, presentation: nil)
        XCTAssertTrue(planned.hasPrefix("27 min · "), planned)
        XCTAssertFalse(planned.contains(" kg"), "first-week loads are established, never a suggested number (GAP-10)")
    }

    func testWeekRangeReadsLikeTheFigma() {
        XCTAssertEqual(Fmt.weekRange("2026-11-16"), "16 a 22 de novembro")
        XCTAssertEqual(Fmt.weekRange("2026-11-30"), "30 nov a 6 dez")
    }
}
