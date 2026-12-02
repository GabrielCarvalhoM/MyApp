import CoachingPresentation
import Foundation
import XCTest
@testable import RepMileUI

/// QRE #190 (P2-1, P2-2, P2-4) on the engine's race29 capture: today 1 Dec, week 1 from 7 Dec, the 10K on Tuesday 5 Jan (week 5), and the
/// engine plans POST_EVENT / NEXT_BLOCK weeks after it. And the copy table is the source of every shipped string table.
final class PlanI176ReviewTests: XCTestCase {
    private let plan = try! Repo.store.decode(PlanView.self, "race29-plan", at: "view")
    private let weeks = try! Repo.store.decode([Week].self, "race29-sessions", at: "weeks")
    private let entries = try! Repo.store.decode(WeekPlanProjection.self, "race29-week-plan").weeks
    private let logged = try! Repo.store.decode(LoggedEntries.self, "race29-logged")

    private var phases: PlanPhasesModel {
        PlanPhasesModel(weeks: weeks, weekPlan: entries, logged: logged, today: plan.today, currentIndex: plan.weekIndex, totalWeeks: plan.weeks)
    }

    /// P2-1: before the plan's first day nothing is "Em curso" and no phase is "Agora".
    func testBeforeTheStartNoWeekIsInCourseAndNoPhaseIsNow() {
        XCTAssertEqual(plan.today, "2026-12-01")
        let m = phases
        XCTAssertTrue(m.intro.hasPrefix("Começa em 7 de dezembro."), m.intro)
        XCTAssertNil(m.headlineRest)
        XCTAssertFalse(m.sections.contains { $0.current }, "no 'Agora' before the start")
        XCTAssertFalse(m.sections.flatMap(\.weeks).contains { $0.state == .current }, "no 'Em curso' before the start")
        XCTAssertEqual(m.sections.first?.weeks.first?.state, .provisional)
    }

    /// P2-2 (c): the headline counts the weeks and named phases up to the race week, not the weeks the engine plans after it.
    func testTheHeadlineCountsTheWeeksToTheRace() {
        XCTAssertEqual(phases.headlineLead, "5 semanas, 4 fases.")
        XCTAssertEqual(phases.sections.compactMap(\.race).first?.weekIndex, 4)
    }

    /// Coordinator decision (02/12, after QRE #190): "Volume até a prova" ends at the race week, as the headline and the Figma 596:2125.
    func testTheVolumeChartEndsAtTheRaceWeek() {
        let chart = phases.chartEntries
        XCTAssertEqual(chart.map(\.index), [0, 1, 2, 3, 4])
        XCTAssertFalse(chart.contains { ($0.startDate ?? "") > "2027-01-05" }, "no bar after the race on 5 Jan")
        XCTAssertEqual(entries.count, 8, "the engine plans three weeks after the race; the chart leaves them out")
    }

    /// The Semana's "Fases até a prova" (`509:351`) ends at the race week too: race29 has no bar after 5 Jan; a plan without a race keeps
    /// every week.
    func testTheWeekChartEndsAtTheRaceWeek() {
        let chart = PlanPhasesModel.toRace(entries, weeks: weeks)
        XCTAssertEqual(chart.map(\.index), [0, 1, 2, 3, 4])
        XCTAssertFalse(chart.contains { ($0.startDate ?? "") > "2027-01-05" })
        XCTAssertEqual(PlanPhasesModel.toRace(entries, weeks: []).count, entries.count, "no race read: nothing is cut")
    }

    private func notes(offset: Int) -> PlanMonthNotes {
        let m = PlanMonthModel(weeks: weeks, today: plan.today, weekPlan: entries, offset: offset)
        return PlanMonthNotes(weeks: weeks, weekPlan: entries, logged: logged, today: plan.today, currentIndex: plan.weekIndex, isInMonth: m.isInMonth)
    }

    /// P2-2 (a, b): January holds the race and sessions after it: no "nada é marcado sozinho"; the taper is the three weeks ending with
    /// the race week (200, 94, 80), never the plan's last three.
    func testJanuaryWithSessionsAfterTheRace() {
        let jan = notes(offset: 1)
        XCTAssertEqual(jan.note, "Terça 5: prova de 10 km.")
        XCTAssertEqual(jan.card?.label, "Rumo à prova")
        XCTAssertEqual(jan.card?.title, "Faltam 35 dias")
        XCTAssertEqual(jan.card?.body, "As três últimas semanas reduzem o volume aos poucos: 200, 94 e 80 minutos de corrida.")
    }

    /// P2-3: the provisional note names no weekday the engine does not use.
    func testTheProvisionalNoteSaysWeeklyReview() {
        let dec = notes(offset: 0)
        XCTAssertEqual(dec.note, "Semanas 2 a 4 são provisórias: cada uma se confirma na virada, pela revisão semanal.")
    }

    // MARK: P2-4

    private static let copy = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Copy/copy.psv").standardized

    /// Every bundled Localizable.strings is exactly what `Copy/gen_strings.py` makes of copy.psv: the same keys, and each value the
    /// language's column or, when it is PENDING_TRANSLATION, the pt-BR text. A table edited by hand (the #183 defect) fails here.
    func testEveryShippedStringTableIsGeneratedFromTheCopyTable() throws {
        let text = try String(contentsOf: Self.copy, encoding: .utf8)
        var rows: [String: [String]] = [:]
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) where !line.hasPrefix("#") {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            XCTAssertEqual(parts.count, 4, String(line))
            rows[parts[0]] = Array(parts.dropFirst())
        }
        XCTAssertGreaterThan(rows.count, 1000)
        for (column, lang) in ["pt-BR", "en", "es"].enumerated() {
            guard let path = L.bundle.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: lang),
                  let table = NSDictionary(contentsOfFile: path) as? [String: String] else { return XCTFail(lang) }
            XCTAssertEqual(Set(table.keys), Set(rows.keys), "\(lang): keys differ from copy.psv "
                           + "(only in the table: \(Set(table.keys).subtracting(rows.keys).sorted().prefix(5)); only in copy.psv: \(Set(rows.keys).subtracting(table.keys).sorted().prefix(5)))")
            for (key, cols) in rows {
                let expected = cols[column] == "PENDING_TRANSLATION" ? cols[0] : cols[column]
                XCTAssertEqual(table[key], expected, "\(lang) \(key)")
            }
        }
    }
}
