import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #163 (Histórico `687:2298`, Progresso `728:68`): every number of the two screens is read from the engine's captures (plan weeks, weekPlan,
/// loggedEntries) through `WeekSummary`; nothing is estimated, and a value the record does not keep stays absent.
final class HistoryProgressDigestTests: XCTestCase {
    private let plan = try! Repo.store.decode(PlanView.self, "13-plan-w1", at: "view")       // today 2026-11-22 (Sunday), week 0
    private let weeks = try! Repo.store.decode([Week].self, "03-sessions", at: "weeks")     // 12 weeks from 2026-11-16, the 10K on 2027-02-07
    private func logged(_ name: String) -> LoggedEntries { try! Repo.store.decode(LoggedEntries.self, name) }
    private var weekPlan: WeekPlanProjection { try! Repo.store.decode(WeekPlanProjection.self, "P-week-plan") }
    private func title(_ e: LoggedEntry) -> String {
        if let id = e.sessionId, let s = weeks.flatMap(\.sessions).first(where: { $0.id == id && $0.date == e.date }) { return TodayContent.title(s) }
        return e.sport?.raw == "STRENGTH" ? L.t("history.unplannedStrength") : L.t("history.unplannedRun")
    }
    private func digest(_ name: String, filter: HistoryFilter = .all, query: String = "", weeks w: [Week]? = nil, today: String? = nil,
                        current: Int? = nil) -> HistoryDigest {
        let l = logged(name)
        return HistoryDigest(entries: l.entries, weeks: w ?? weeks, logged: l, weekPlan: weekPlan, today: today ?? plan.today,
                             currentIndex: current ?? plan.weekIndex, filter: filter, query: query, title: title)
    }

    func testFiltersSortOnlyWhatTheRecordKeeps() {
        let e = logged("P-logged-unplanned").entries
        XCTAssertEqual(e.filter(HistoryFilter.run.matches).count, 3)
        XCTAssertEqual(e.filter(HistoryFilter.strength.matches).count, 1)
        XCTAssertEqual(e.filter(HistoryFilter.planned.matches).map(\.sessionId), ["w0-run-d1"])
        XCTAssertEqual(e.filter(HistoryFilter.unplanned.matches).count, 3)
        XCTAssertEqual(e.filter(HistoryFilter.imported.matches).count, 0, "the athlete's own reports are never 'Importada'")
        let final = logged("P-logged-final").entries
        XCTAssertEqual(final.filter(HistoryFilter.imported.matches).map(\.date), ["2026-11-28"], "only a row the device alone reported")
        XCTAssertFalse(HistoryFilter.allCases.map(\.rawValue).contains("manual"), "the record cannot tell a hand-entered report from an app one")
    }

    func testTheCurrentWeekGroupsByDayNewestFirstWithTheRecordsCounts() {
        let d = digest("P-logged-after-w0")
        XCTAssertEqual(d.sections.map(\.id), ["week-0"])
        let s = d.sections[0]
        XCTAssertEqual(s.kind, .current)
        XCTAssertEqual(s.days.map(\.date), ["2026-11-22", "2026-11-21", "2026-11-19", "2026-11-18", "2026-11-17"])
        XCTAssertEqual(s.days.first { $0.date == "2026-11-21" }?.entries.count, 2, "two sessions on Saturday: one day group")
        XCTAssertEqual(s.dueAndDone?.due, 6)
        XCTAssertEqual(s.dueAndDone?.done, 5, "Thursday's run is the athlete's own 'not done'")
        XCTAssertEqual(s.ahead, 0)
        XCTAssertEqual(HistoryWeekSection.label(s, firstBeforePlan: false), "Esta semana · 16–22 nov")
    }

    func testBeforeTodayOnlyCountsAsDueAndAPastWeekCountsAll() {
        let early = digest("P-logged-two-voices", today: "2026-11-18")
        XCTAssertEqual(early.sections.first?.dueAndDone?.due, 1, "only Tuesday's done run; today's and later sessions are not yet due")
        XCTAssertEqual(early.sections.first?.ahead, 5)
        let past = digest("P-logged-final", today: "2026-11-28", current: 1)
        XCTAssertEqual(past.sections.map(\.id), ["week-1", "week-0"])
        XCTAssertEqual(past.sections[1].kind, .past)
        XCTAssertEqual(past.sections[1].dueAndDone?.due, 6)
        XCTAssertEqual(HistoryWeekSection.label(past.sections[1], firstBeforePlan: false), "Semana 1 · 16–22 nov")
    }

    func testSearchMatchesTitlesAndLoggedExercisesAndFiltersCombine() {
        let goblet = digest("P-logged-after-w0", query: "GOBLET")
        XCTAssertEqual(goblet.sections.flatMap(\.days).flatMap(\.entries).map(\.sessionId), ["w0-str-d2"], "diacritics and case ignored")
        XCTAssertTrue(digest("P-logged-after-w0", query: "zzz").sections.isEmpty)
        XCTAssertEqual(digest("P-logged-after-w0", filter: .strength).sections.flatMap(\.days).flatMap(\.entries).count, 2)
    }

    func testOutsideThePlanGroupsByCalendarWeekAndSaysBeforePlan() {
        let laterWeeks = weeks.filter { $0.index >= 1 }                                    // the plan "starts" on 2026-11-23
        let d = digest("P-logged-final", weeks: laterWeeks, today: "2026-11-28", current: 1)
        XCTAssertEqual(d.sections.map(\.id), ["week-1", "outside-2026-11-16"])
        XCTAssertEqual(d.sections[1].kind, .outside(beforePlan: true))
        XCTAssertEqual(d.firstBeforePlanId, "outside-2026-11-16")
        XCTAssertEqual(HistoryWeekSection.label(d.sections[1], firstBeforePlan: true), "Antes do plano · 16–22 nov")
        XCTAssertFalse(d.sections[1].allImported, "the athlete's reports are not said to be imported from Apple Saúde")
        XCTAssertEqual(HistoryDigest.range("2026-10-26"), "26 out–1 nov")
    }

    func testRowDetailIsTheRecordsOwn() {
        let e = logged("P-logged-after-w0").entries
        XCTAssertEqual(HistoryRowDetail.line(e.first { $0.sessionId == "w0-str-d2" }!), "27 min · 8 séries · agachamento goblet 2 × 8 a 20 kg um implemento")
        XCTAssertEqual(HistoryRowDetail.line(e.first { $0.sessionId == "w0-run-d3" }!), "Não feito", "a not-done row shows no dose")
        XCTAssertEqual(HistoryRowDetail.line(e.first { $0.sessionId == "w0-run-d1" }!), "40:00", "distances stay in their voices' lines")
    }

    func testLoadsCompareOnlyTheSameExerciseRepsAndUnit() {
        let entries = logged("P-logged-after-w0").entries + logged("P-logged-unplanned").entries.filter(\.unplanned)
        let loads = LoadProgress.from(entries)
        let goblet = loads.first!
        XCTAssertEqual(goblet.exerciseId, "goblet-squat", "the most logged exercise first")
        XCTAssertTrue(goblet.compared)
        XCTAssertEqual(goblet.first.top, 20); XCTAssertEqual(goblet.latest.top, 16); XCTAssertEqual(goblet.reps, 8)
        XCTAssertEqual(goblet.deltaText, "−4 kg um implemento", "a lower load is said as such, never hidden")
        XCTAssertEqual(goblet.latest.sets, 1)
        XCTAssertFalse(loads.dropFirst().contains(where: \.compared), "one record per exercise: nothing to compare")
        XCTAssertNil(loads[1].deltaText)
        XCTAssertTrue(LoadProgress.from(logged("P-logged-after-w0").entries.filter { $0.sport?.raw == "RUN" }).isEmpty)
    }

    func testSinceStartNeedsAPastWeekOrAComparableLoad() {
        XCTAssertNil(HistorySinceStart(weeks: weeks, logged: logged("P-logged-after-w0"), weekPlan: weekPlan, today: plan.today, currentIndex: 0),
                     "first week and no comparable load: nothing to say yet")
        let s = HistorySinceStart(weeks: weeks, logged: logged("P-logged-final"), weekPlan: weekPlan, today: "2026-11-28", currentIndex: 1)
        XCTAssertEqual(s?.start, "2026-11-16"); XCTAssertEqual(s?.weeksSoFar, 2)
        XCTAssertEqual(s?.pastWeeks, 1); XCTAssertEqual(s?.completeWeeks, 0, "one planned run reported as not done: the week is not complete")
        XCTAssertNil(HistorySinceStart(weeks: weeks, logged: logged("P-logged-final"), weekPlan: weekPlan, today: nil, currentIndex: 1), "no plan day: nil, not zero")
    }

    func testProgressTotalsAreThePlannedSessionsTheRecordKeepsAsDone() {
        let d = ProgressDigest(weeks: weeks, logged: logged("P-logged-after-w0"), weekPlan: weekPlan, today: plan.today, currentIndex: 0, totalWeeks: 12)
        XCTAssertEqual(d.start, "2026-11-16")
        XCTAssertEqual(d.due, 6); XCTAssertEqual(d.done, 5)
        XCTAssertEqual(d.runMinutes, 160); XCTAssertEqual(d.runSessions, 3)
        XCTAssertEqual(d.runKm, 7.06 + 7.06 + 13.15, accuracy: 0.001, "measured, else declared")
        XCTAssertEqual(d.runsWithDistance, 3)
        XCTAssertEqual(d.strengthMinutes, 54); XCTAssertEqual(d.strengthSessions, 2); XCTAssertEqual(d.strengthSets, 16, "8 logged sets in each report")
        XCTAssertNil(d.timeSplit, "no closed week yet")
        XCTAssertEqual(d.current?.index, 0)
        XCTAssertEqual(d.ahead.count, 11)
        XCTAssertNil(d.ahead.first?.due, "a week ahead has nothing due")
        XCTAssertEqual(d.weeks.last?.hasRace, true)
        XCTAssertEqual(ProgressDigest.goalEvent(weeks: weeks, forecast: nil), "10K")
    }

    func testTimeSplitIsTheClosedWeeksMeanAndUnplannedAddNothing() {
        let d = ProgressDigest(weeks: weeks, logged: logged("P-logged-final"), weekPlan: weekPlan, today: "2026-11-28", currentIndex: 1, totalWeeks: 12)
        let t = try! XCTUnwrap(d.timeSplit)
        XCTAssertEqual(t.weeks, [1]); XCTAssertEqual(t.runPerWeek, 160); XCTAssertEqual(t.strengthPerWeek, 54)
        XCTAssertEqual(t.runShare, 160.0 / 214.0, accuracy: 0.0001)
        XCTAssertEqual(d.runMinutes, 160, "the unplanned device run of Saturday 28 stays in Histórico")
    }

    func testAContestedDistanceCountsAsTheSmallerOfTheTwo() {
        let row = logged("P-logged-unplanned").entries.first { $0.sessionId == "w0-run-d1" }!
        let c = try! XCTUnwrap(row.contested)
        XCTAssertEqual(ProgressDigest.countedKm(row), min(12.5, c.distanceKm))
        XCTAssertEqual(ProgressDigest.countedKm(logged("P-logged-after-w0").entries.first { $0.sessionId == "w0-run-d5" }!), 7.06, "declared when nothing was measured")
        XCTAssertNil(ProgressDigest.countedKm(logged("P-logged-after-w0").entries.first { $0.sessionId == "w0-str-d2" }!))
    }

    // MARK: QRE #168

    /// An entry in the engine's `loggedEntries` shape, for set combinations the captures do not hold.
    private func strength(_ date: String, _ sets: [(Int, Double, String)]) -> LoggedEntry {
        let s = sets.map { #"{"reps": \#($0.0), "load": {"value": \#($0.1), "unit": "KG", "convention": "\#($0.2)"}, "rir": 2}"# }.joined(separator: ",")
        let json = #"{"eventId": "ev-\#(date)", "sessionId": null, "date": "\#(date)", "observedAt": null, "channels": ["ATHLETE"], "sport": "STRENGTH", "unplanned": true, "completed": true, "minutes": 40, "measuredKm": null, "declaredKm": null, "contested": null, "measurement": null, "gpsQuality": null, "rpe": null, "stopReason": null, "exercises": [{"id": "back-squat", "sets": [\#(s)]}], "response": null, "voices": [], "unplannedMerge": false, "superseded": false, "correctionOf": null, "conflicted": false}"#
        return try! JSONDecoder().decode(LoggedEntry.self, from: Data(json.utf8))
    }

    func testMainLiftCountsOnlyTheSetsAtTheTopLoad() {
        let e = strength("2026-11-18", [(5, 60, "TOTAL"), (5, 65, "TOTAL"), (5, 70, "TOTAL"), (5, 72.5, "TOTAL")])
        XCTAssertTrue(HistoryRowDetail.line(e).hasSuffix("1 × 5 a 72,5 kg total"), HistoryRowDetail.line(e))
        let two = strength("2026-11-18", [(5, 70, "TOTAL"), (5, 72.5, "TOTAL"), (5, 72.5, "TOTAL")])
        XCTAssertTrue(HistoryRowDetail.line(two).hasSuffix("2 × 5 a 72,5 kg total"), HistoryRowDetail.line(two))
    }

    func testLoadsNeverCompareDifferentConventions() {
        let perHand = strength("2026-11-18", [(8, 20, "PER_HAND"), (8, 20, "PER_HAND")])
        let total = strength("2026-11-25", [(8, 40, "TOTAL")])
        let loads = LoadProgress.from([perHand, total])
        XCTAssertFalse(loads.first!.compared, "20 kg per hand and 40 kg total are two different measures: no '+20 kg'")
        XCTAssertNil(loads.first!.deltaText)
        let later = strength("2026-11-25", [(8, 22.5, "PER_HAND")])
        let same = LoadProgress.from([perHand, later]).first!
        XCTAssertEqual(same.deltaText, "+2,5 kg por mão")
        XCTAssertEqual(same.unitText, "kg por mão")
    }

    func testTheConstancyHeadlineIsTheCurrentWeeksOwnCount() {
        let d = ProgressDigest(weeks: weeks, logged: logged("P-logged-final"), weekPlan: weekPlan, today: "2026-11-28", currentIndex: 1, totalWeeks: 12)
        let c = try! XCTUnwrap(d.current)
        XCTAssertEqual(c.index, 1)
        XCTAssertEqual(c.done, 0, "no planned session of week 2 is in the record")
        XCTAssertEqual(d.done, 5, "plan to date counts week 1 too: never the headline of week 2")
        XCTAssertLessThan(c.due ?? 0, d.due)
    }

    func testSinceStartComparesOnlyLoadsFromThePlansStart() {
        func json(_ e: [(String, Double)]) -> String {
            let rows = e.map { d, v in #"{"eventId": "ev-\#(d)", "sessionId": null, "date": "\#(d)", "observedAt": null, "channels": ["ATHLETE"], "sport": "STRENGTH", "unplanned": true, "completed": true, "minutes": 40, "measuredKm": null, "declaredKm": null, "contested": null, "measurement": null, "gpsQuality": null, "rpe": null, "stopReason": null, "exercises": [{"id": "back-squat", "sets": [{"reps": 8, "load": {"value": \#(v), "unit": "KG", "convention": "TOTAL"}, "rir": 2}]}], "response": null, "voices": [], "unplannedMerge": false, "superseded": false, "correctionOf": null, "conflicted": false}"# }
            return #"{"projections": "RM-APP-PROJECTIONS-1", "entries": [\#(rows.joined(separator: ","))]}"#
        }
        func since(_ e: [(String, Double)]) -> HistorySinceStart? {
            HistorySinceStart(weeks: weeks, logged: try! JSONDecoder().decode(LoggedEntries.self, from: Data(json(e).utf8)), weekPlan: weekPlan,
                              today: "2026-11-28", currentIndex: 1)
        }
        XCTAssertTrue(since([("2026-11-09", 60), ("2026-11-25", 65)])?.loads.isEmpty ?? false, "a record from before the plan is not 'since the start'")
        XCTAssertEqual(since([("2026-11-17", 60), ("2026-11-25", 65)])?.loads.first?.deltaText, "+5 kg total")
    }
}
