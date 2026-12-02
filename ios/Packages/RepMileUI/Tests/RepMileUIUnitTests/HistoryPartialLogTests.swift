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
        XCTAssertEqual(HistoryLogged.of(completed: false, minutes: nil, exercises: [], measuredKm: nil, declaredKm: 3.2), .partial)
        XCTAssertEqual(HistoryLogged.of(completed: false, minutes: 0, exercises: [], measuredKm: 0, declaredKm: nil), .notDone)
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
