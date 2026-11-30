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
        // QRE #131 P2-3: the engine marks these past sessions non-executable; only an executable PLANNED session can be "sem registro".
        XCTAssertEqual(state(early, "w0-run-d3"), .elapsed, "absence is never 'não feita', and a non-executable session is never 'sem registro'")
        XCTAssertEqual(state(early, "w0-str-d2"), .elapsed)
        XCTAssertEqual(state(early, "w0-run-d6"), .next, "today's long run is the next session")
        XCTAssertEqual(early.days.flatMap(\.rows).filter { $0.state == .missed || $0.state == .noRecord }.count, 0)
    }

    func testOnlyOneNextAndOnlyInTheCurrentWeek() {
        let s = summary("P-logged-two-voices", today: "2026-11-18")
        XCTAssertEqual(s.days.flatMap(\.rows).filter { $0.state == .next }.map(\.session.id), ["w0-run-d6"],
                       "Wednesday's strength is not executable in the engine's view: the next executable session is Sunday's long run")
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
        XCTAssertEqual(PlanRowDetail.done(wed, entries.first { $0.sessionId == "w0-str-d2" }!), "27 min · 5 exercícios · 8 séries",
                       "what the record keeps (8 logged sets), never the plan's sets")
        let unplanned = logged("P-logged-unplanned").entries.first { $0.unplanned && $0.sport?.raw == "RUN" }!
        XCTAssertEqual(PlanRowDetail.unplanned(unplanned), "30:00 · avulsa, fora do plano", "no distance in the record, none shown")
        let planned = PlanRowDetail.planned(wed, presentation: nil)
        XCTAssertTrue(planned.hasPrefix("27 min · "), planned)
        XCTAssertFalse(planned.contains(" kg"), "first-week loads are established, never a suggested number (GAP-10)")
    }

    /// QRE #131 P2-3, with the engine's own answer to an accepted unavailable day (`actions-B2-accept-unavailable`): Sunday's long run is
    /// SKIPPED and not executable. It is never "Próxima" nor "sem registro", and its 80 minutes leave the week's planned volume.
    func testASkippedSessionIsNeverNextNorNoRecordAndAddsNoVolume() throws {
        let view = try Repo.store.decode(PlanView.self, "actions-B2-accept-unavailable", at: "view")
        let w = try XCTUnwrap(view.week)
        let plan0 = try XCTUnwrap(weekPlan.weeks.first { $0.index == w.index })
        let s = WeekSummary(week: w, logged: nil, weekPlan: plan0, today: view.today, currentIndex: view.weekIndex)
        let sunday = s.days.flatMap(\.rows).first { $0.session.id == "w0-run-d6" }
        XCTAssertEqual(sunday?.session.status.raw, "SKIPPED")
        XCTAssertEqual(sunday?.state, .skipped)
        XCTAssertEqual(s.days.flatMap(\.rows).filter { $0.state == .next }.map(\.session.id), ["w0-run-d1"])
        XCTAssertEqual(s.totalSessions, 5, "the skipped session is not counted")
        XCTAssertEqual(s.runPlannedMinutes, plan0.plannedRunMinutes, "the run volume is the plan's own weekly figure (weekPlan), never a sum")
        XCTAssertEqual(s.plannedMinutes, 80 + 27 + 40 + 40 + 27, "the week's time adds the five sessions left; Sunday's skipped 80 is not added")
        let later = WeekSummary(week: w, logged: nil, weekPlan: nil, today: "2026-11-23", currentIndex: view.weekIndex)
        XCTAssertNotEqual(later.days.flatMap(\.rows).first { $0.session.id == "w0-run-d6" }?.state, .noRecord)
    }

    /// #135 survey (FD-3 interim): a run stopped with minutes is partial for the engine, so it is never "não feita". No capture keeps a
    /// stopped planned run as its own row (the only stop with minutes is the athlete's voice in `P-logged-conflict`: completed false,
    /// 5 min, SYMPTOM), so the engine's own not-done Thursday row of `P-logged-after-w0` is read with those two values of that voice.
    func testAStopWithMinutesIsNeverNotDone() throws {
        let conflict = try XCTUnwrap(logged("P-logged-conflict").entries.first?.voices.first { $0.channel.raw == "ATHLETE" })
        XCTAssertEqual(conflict.completed, false)
        let minutes = try XCTUnwrap(conflict.minutes)
        XCTAssertGreaterThan(minutes, 0)
        var obj = try Repo.store.object("P-logged-after-w0")
        var rows = try XCTUnwrap(obj["entries"] as? [[String: Any]])
        let i = try XCTUnwrap(rows.firstIndex { $0["sessionId"] as? String == "w0-run-d3" })
        rows[i]["minutes"] = minutes; rows[i]["stopReason"] = conflict.stopReason?.raw
        obj["entries"] = rows
        let stoppedLog = try JSONDecoder().decode(LoggedEntries.self, from: JSONSerialization.data(withJSONObject: obj))
        let s = WeekSummary(week: week, logged: stoppedLog, weekPlan: nil, today: plan.today, currentIndex: plan.weekIndex)
        XCTAssertEqual(state(s, "w0-run-d3"), .stopped, "a stop with minutes is not 'não feita'")
        XCTAssertEqual(s.doneSessions, 5, "nor complete: not counted as done")
        XCTAssertEqual(state(summary("P-logged-after-w0"), "w0-run-d3"), .missed, "the engine's not-done row, no minutes: 'não feita'")
    }

    /// QRE #131 P3-1 (until FD-16): a past day with no record that is not "sem registro" reads as past: never next, never planned ahead.
    func testAPastSessionWithoutARecordNeverLooksUpcoming() {
        let s = summary("P-logged-two-voices")
        let past = s.days.flatMap(\.rows).filter { $0.session.date < plan.today && $0.entry == nil }
        XCTAssertFalse(past.isEmpty)
        XCTAssertTrue(past.allSatisfy { $0.state == .elapsed }, "\(past.map { ($0.session.id, $0.state) })")
        XCTAssertFalse(s.days.flatMap(\.rows).contains { $0.state == .planned && $0.session.date < plan.today })
    }

    /// QRE #131 P3-2: a hold always offers a way back; when the view names no held sport, the single declaration.
    func testAHoldAlwaysHasAWayBack() throws {
        let held = try Repo.store.decode(PlanView.self, "17-plan-blocked", at: "view")
        XCTAssertEqual(PlanPausedView.WayBack.of(held), .perSport([.run, .strength]))
        var obj = try Repo.store.object("17-plan-blocked")
        var view = try XCTUnwrap(obj["view"] as? [String: Any])
        view["sports"] = [String: Any]()   // the engine's hold with no sport named (only this key changed)
        obj["view"] = view
        let unnamed = try JSONDecoder().decode(PlanView.self, from: JSONSerialization.data(withJSONObject: view))
        XCTAssertNotNil(unnamed.hold)
        XCTAssertEqual(PlanPausedView.WayBack.of(unnamed), .single)
    }

    /// QRE #131 P3-5: the Figma short date in pt and es; English keeps its own order.
    func testShortDatePerLocale() {
        XCTAssertEqual(Fmt.weekdayAndDate("2026-11-12", locale: Locale(identifier: "pt-BR")), "Qui, 12 nov")
        XCTAssertEqual(Fmt.weekdayAndDate("2026-11-12", locale: Locale(identifier: "es")), "Jue, 12 nov")
        XCTAssertEqual(Fmt.weekdayAndDate("2026-11-12", locale: Locale(identifier: "en")), "Thu, Nov 12")
    }

    /// QRE #131 P3-6: without the plan's index a week is not "ahead" (no provisional notice) nor past or current.
    func testWithoutThePlansIndexTheWeekHasNoTiming() {
        let s = WeekSummary(week: week, logged: logged("P-logged-two-voices"), weekPlan: nil, today: plan.today, currentIndex: nil)
        XCTAssertEqual(s.timing, .unknown)
        XCTAssertFalse(s.days.flatMap(\.rows).contains { $0.state == .next || $0.state == .noRecord })
        XCTAssertNil(s.todayRunMinutes)
    }

    func testTheHoldTimeIsShownOnlyWhenItIsTodayOnTheDevice() {
        let utc = TimeZone(identifier: "UTC")!
        let now = ISO8601DateFormatter().date(from: "2026-11-24T15:00:00Z")!
        XCTAssertNotNil(Fmt.timeToday("2026-11-24T12:00:00.000Z", now: now, in: utc))
        XCTAssertNil(Fmt.timeToday("2026-11-23T12:00:00.000Z", now: now, in: utc), "another day: the sentence goes without a time")
        XCTAssertNil(Fmt.timeToday("not a date", now: now, in: utc))
    }

    /// QRE #131 P2-4: a done strength report whose row keeps no exercises (`exercises` is optional in the projection; no capture holds one,
    /// so the engine's own Wednesday row is read with that one key removed) shows its minutes only, never the plan's exercises and sets.
    func testADoneRowWithoutExercisesShowsNoPlannedVolume() throws {
        var obj = try Repo.store.object("P-logged-after-w0")
        var rows = try XCTUnwrap(obj["entries"] as? [[String: Any]])
        let i = try XCTUnwrap(rows.firstIndex { $0["sessionId"] as? String == "w0-str-d2" })
        rows[i].removeValue(forKey: "exercises"); obj["entries"] = rows
        let entries = try JSONDecoder().decode(LoggedEntries.self, from: JSONSerialization.data(withJSONObject: obj))
        let wed = week.sessions.first { $0.id == "w0-str-d2" }!
        XCTAssertNotNil(wed.prescription?.exercises, "the plan has exercises to leak")
        XCTAssertEqual(PlanRowDetail.done(wed, entries.entries.first { $0.sessionId == "w0-str-d2" }!), "27 min")
    }

    /// History's result line (Figma 50 `531:1630` "Qua 12 nov") and the long date (Hoje `572:675` "Quinta · 12 nov").
    func testHistoryAndLongDatesReadLikeTheFigma() {
        XCTAssertEqual(Fmt.weekdayDayMonth("2026-11-11"), "Qua 11 nov")
        XCTAssertEqual(Fmt.longDay("2026-11-12"), "Quinta · 12 nov")
    }

    func testWeekRangeReadsLikeTheFigma() {
        XCTAssertEqual(Fmt.weekRange("2026-11-16"), "16 a 22 de novembro")
        XCTAssertEqual(Fmt.weekRange("2026-11-30"), "30 nov a 6 dez")
    }
}
