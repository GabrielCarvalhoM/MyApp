import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #186: Histórico never puts "Não feito" in the athlete's voice for a log they made. Every row is the real engine's record: a full strength
/// session and the athlete's own "não fiz" (`P-logged-after-w0`), and two partial logs of due sessions (`Captures/i186-partial-logged`,
/// `capture-engine.mjs` section 10): a run "Fiz só uma parte" with 25 min, and a strength session with two of its sets stated and 30 min,
/// which the contract keeps as completed false (not every prescribed set stated).
final class HistoryPartialLogTests: XCTestCase {
    private func entry(_ file: String, _ sessionId: String) throws -> LoggedEntry {
        try XCTUnwrap(Repo.store.decode(LoggedEntries.self, file).entries.first { $0.sessionId == sessionId }, "\(file) \(sessionId)")
    }
    private var full: LoggedEntry { get throws { try entry("P-logged-after-w0", "w0-str-d2") } }
    private var none: LoggedEntry { get throws { try entry("P-logged-after-w0", "w0-run-d3") } }
    private var partialStrength: LoggedEntry { get throws { try entry("i186-partial-logged", "w0-str-d1") } }
    private var partialRun: LoggedEntry { get throws { try entry("i186-partial-logged", "w0-run-d0") } }
    /// A day none of the rows was logged on: no time of day in the line.
    private let later = ISO8601DateFormatter().date(from: "2027-01-01T12:00:00Z")!

    func testTheEngineKeepsThePartialLogsAsStated() throws {
        let s = try partialStrength, r = try partialRun
        XCTAssertFalse(s.completed, "two of the prescribed sets: the contract's completed is false")
        XCTAssertEqual(s.minutes, 30)
        XCTAssertEqual(s.exercises?.flatMap(\.sets).compactMap(\.reps), [5, 3], "only the two stated sets, none imputed")
        XCTAssertFalse(r.completed, "the athlete's 'Fiz só uma parte'")
        XCTAssertEqual(r.minutes, 25)
    }

    func testFullPartialAndNoneAreTold() throws {
        XCTAssertEqual(try full.logged, .done)
        XCTAssertEqual(try partialStrength.logged, .partial)
        XCTAssertEqual(try partialRun.logged, .partial)
        XCTAssertEqual(try none.logged, .notDone, "nothing stated: the athlete's own 'não fiz'")
        XCTAssertEqual(try partialStrength.voices.map(\.logged), [.partial])
        XCTAssertEqual(try none.voices.map(\.logged), [.notDone])
        // Something stated, whatever it is, is never "not done"; nothing stated never becomes partial.
        XCTAssertEqual(HistoryLogged.of(completed: false, minutes: nil, exercises: [], measuredKm: nil, declaredKm: 3.2, stopReason: nil, rpe: nil), .partial)
        XCTAssertEqual(HistoryLogged.of(completed: false, minutes: 0, exercises: [], measuredKm: 0, declaredKm: nil, stopReason: nil, rpe: nil), .notDone)
    }

    func testRowSaysOnlyWhatThePartialLogDeclared() throws {
        XCTAssertEqual(HistoryRowDetail.line(try full, now: later), "27 min · 8 séries · agachamento goblet 2 × 8 a 20 kg um implemento")
        let strength = HistoryRowDetail.line(try partialStrength, now: later)
        XCTAssertEqual(strength, "30 min · 2 séries · agachamento goblet 1 × 5 a 16 kg um implemento", "the declared minutes, sets and load")
        XCTAssertEqual(HistoryRowDetail.line(try partialRun, now: later), "25:00", "the declared minutes, as a run row says them")
        XCTAssertEqual(HistoryRowDetail.line(try none, now: later), "Não feito", "the athlete's own 'não fiz' keeps its words")
        for e in [try partialStrength, try partialRun] {
            let line = HistoryRowDetail.line(e, now: later)
            XCTAssertFalse(line.contains(L.t("history.notDone")), line)
            XCTAssertFalse(line.contains(L.t("today.card.done")), "a partial log is never said to be done: \(line)")
        }
    }

    func testVoiceSaysOnlyWhatTheAthleteDeclared() throws {
        XCTAssertEqual(try full.voices.map(HistoryRowDetail.voice), ["Feito · 27 min"])
        XCTAssertEqual(try partialStrength.voices.map(HistoryRowDetail.voice), ["30 min"], "never 'Não feito · 30 min'")
        XCTAssertEqual(try partialRun.voices.map(HistoryRowDetail.voice), ["25 min"])
        XCTAssertEqual(try none.voices.map(HistoryRowDetail.voice), ["Não feito"])
    }
}

/// QRE #198: one rule for both day marks (P2-1), the edges of "stated" (P3-1) and the conflicted voice (P3-2).
final class HistoryPartialRuleTests: XCTestCase {
    private func logged(_ name: String) throws -> LoggedEntries { try Repo.store.decode(LoggedEntries.self, name) }
    /// An engine row with some fields replaced (the record's own shape; the edges the app never sends but the record may keep).
    private func edited(_ change: (inout [String: Any]) -> Void) throws -> LoggedEntry {
        let data = try Data(contentsOf: Repo.captures.appendingPathComponent("i186-partial-logged.json"))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var e = try XCTUnwrap((root["entries"] as? [[String: Any]])?.first { $0["sessionId"] as? String == "w0-str-d1" })
        for k in ["minutes", "exercises", "measuredKm", "declaredKm", "stopReason", "rpe"] { e[k] = NSNull() }
        change(&e)
        return try JSONDecoder().decode(LoggedEntry.self, from: JSONSerialization.data(withJSONObject: e))
    }
    private let later = ISO8601DateFormatter().date(from: "2027-01-01T12:00:00Z")!

    /// P2-1: in `history-partial` the week band (`DayMark`, from `WeekSummary`) and the day mark (`HistoryDayMark`, from the record) agree on
    /// every day and sport; a partial log is solid in both, the athlete's own "não fiz" outlined in both.
    func testBothDayMarksFollowOneRule() throws {
        func check(sessions: String, logged name: String, weekPlan: String, today: String, solid: Set<String>, outlined: Set<String>) throws {
            let week = try XCTUnwrap(try Repo.store.decode([Week].self, sessions, at: "weeks").first { $0.index == 0 })
            let l = try logged(name)
            let wp = try Repo.store.decode(WeekPlanProjection.self, weekPlan).weeks.first { $0.index == 0 }
            let summary = WeekSummary(week: week, logged: l, weekPlan: wp, today: today, currentIndex: 0)
            var seen = Set<String>()
            for day in summary.days {
                for sport in ["RUN", "STRENGTH"] {
                    let rows = day.rows.filter { $0.session.sport.raw == sport && $0.entry != nil }
                    guard !rows.isEmpty else { continue }
                    let entries = l.entries.filter { !$0.superseded && $0.date == day.date && $0.sport?.raw == sport }
                    let band = DayMark.filled(rows), mark = HistoryDayMark.filled(entries)
                    XCTAssertEqual(band, mark, "\(name) \(day.date) \(sport): the band and the day mark disagree")
                    if band { seen.insert("\(day.date) \(sport)") }
                    if outlined.contains("\(day.date) \(sport)") { XCTAssertFalse(band, "\(day.date) \(sport) is the athlete's 'não fiz'") }
                }
            }
            XCTAssertTrue(solid.isSubset(of: seen), "\(name): solid \(seen), expected \(solid)")
        }
        try check(sessions: "i186-partial-sessions", logged: "i186-partial-logged", weekPlan: "i186-partial-week-plan", today: "2026-12-02",
                  solid: ["2026-12-01 RUN", "2026-12-02 STRENGTH"], outlined: [])
        try check(sessions: "03-sessions", logged: "P-logged-after-w0", weekPlan: "P-week-plan", today: "2026-11-22",
                  solid: ["2026-11-18 STRENGTH"], outlined: ["2026-11-19 RUN"])
        let partial = try logged("i186-partial-logged").entries
        XCTAssertEqual(partial.map { WeekSummary.state($0.logged) }, [.stopped, .stopped], "Plano reads a partial log as `stopped`, never `missed`")
        XCTAssertTrue(HistoryDayMark.filled(partial))
    }

    /// P3-1: zero minutes are never a duration nor a declaration; only a set with repetitions or a load counts; a stop or an effort counts.
    func testTheEdgesOfStated() throws {
        let zero = try edited { $0["minutes"] = 0 }
        XCTAssertEqual(zero.logged, .notDone, "0 min, nothing else: the athlete's 'não fiz'")
        XCTAssertEqual(HistoryRowDetail.line(zero, now: later), "Não feito")

        let zeroWithSets = try edited { $0["minutes"] = 0; $0["exercises"] = [["id": "goblet-squat", "sets": [["reps": 5, "load": NSNull(), "rir": NSNull()], ["reps": 3, "load": NSNull(), "rir": NSNull()]]]] }
        XCTAssertEqual(zeroWithSets.logged, .partial)
        XCTAssertEqual(HistoryRowDetail.line(zeroWithSets, now: later), "2 séries", "no '0 min' in the line")

        let emptySets = try edited { $0["exercises"] = [["id": "goblet-squat", "sets": [["reps": NSNull(), "load": NSNull(), "rir": NSNull()]]]] }
        XCTAssertEqual(emptySets.logged, .notDone, "a set with neither repetitions nor load says nothing")
        XCTAssertEqual(HistoryLogged.statedSets(emptySets.exercises), 0)

        let loadOnly = try edited { $0["exercises"] = [["id": "goblet-squat", "sets": [["reps": NSNull(), "load": ["value": 16, "unit": "KG", "convention": "SINGLE_IMPLEMENT"], "rir": NSNull()]]]] }
        XCTAssertEqual(loadOnly.logged, .partial)
        XCTAssertEqual(HistoryLogged.statedSets(loadOnly.exercises), 1)

        let stop = try edited { $0["stopReason"] = "TIME" }
        XCTAssertEqual(stop.logged, .partial, "a stop is the athlete's statement")
        XCTAssertFalse(HistoryRowDetail.line(stop, now: later).contains("Não feito"))

        let rpe = try edited { $0["rpe"] = 6 }
        XCTAssertEqual(rpe.logged, .partial, "an effort is the athlete's statement")
        XCTAssertFalse(HistoryRowDetail.line(rpe, now: later).contains("Não feito"))

        let measured = try edited { $0["measuredKm"] = 2.4 }
        XCTAssertEqual(measured.logged, .partial, "a device that measured a distance saw a session happen")
    }

    /// P3-2: the conflicted row (`P-logged-conflict`): the device's voice is done, the athlete's is a stop for a symptom after 5 min, said
    /// with its minutes and never "Não feito" (the stop stays on its own line).
    func testTheConflictedAthleteVoiceSaysItsMinutes() throws {
        let e = try XCTUnwrap(try logged("P-logged-conflict").entries.first)
        let voices = Dictionary(uniqueKeysWithValues: e.voices.map { ($0.channel.raw, $0) })
        XCTAssertEqual(voices["ATHLETE"].map(HistoryRowDetail.voice), "5 min")
        XCTAssertEqual(voices["ATHLETE"]?.logged, .partial)
        XCTAssertEqual(voices["DEVICE"].map(HistoryRowDetail.voice), "Feito · 40 min")
    }
}
