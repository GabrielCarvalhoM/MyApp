import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #102 (Figma 30 `596:1403`, `596:1812`): the month on screen, its Monday-first rows, the plan-bounded navigation and the weeks line.
final class PlanMonthModelTests: XCTestCase {
    private let weeks = try! Repo.store.decode([Week].self, "03-sessions", at: "weeks")             // 12 weeks from 2026-11-16
    private let entries = try! Repo.store.decode(WeekPlanProjection.self, "P-week-plan").weeks

    func testTheCurrentMonthIsTodaysAndStartsOnMonday() {
        let m = PlanMonthModel(weeks: weeks, today: "2026-11-22", weekPlan: entries, offset: 0)
        XCTAssertEqual(m.title, "Novembro")
        XCTAssertEqual(m.rows.first?.first, "2026-10-26", "the Monday on or before 1 November")
        XCTAssertEqual(m.rows.last?.last, "2026-12-06", "the Sunday on or after 30 November")
        XCTAssertTrue(m.rows.allSatisfy { $0.count == 7 })
        XCTAssertTrue(m.isInMonth("2026-11-01"))
        XCTAssertFalse(m.isInMonth("2026-10-31"))
        XCTAssertFalse(m.canGoBack, "the plan starts in November")
        XCTAssertTrue(m.canGoForward)
        XCTAssertEqual(m.subtitle?.hasPrefix("Semanas 1 a 3"), true, m.subtitle ?? "nil")
    }

    func testNavigationStopsAtThePlansLastMonth() {
        let feb = PlanMonthModel(weeks: weeks, today: "2026-11-22", weekPlan: entries, offset: 3)
        XCTAssertEqual(feb.title, "Fevereiro")
        XCTAssertFalse(feb.canGoForward, "the last week starts 1 February 2027")
        XCTAssertTrue(feb.canGoBack)
        XCTAssertEqual(feb.todayMonthName, "novembro", "'Voltar para novembro'")
    }

    func testAMonthTheWeeksDoNotTouchHasNoWeeksLine() {
        XCTAssertNil(PlanMonthModel(weeks: weeks, today: "2026-11-22", weekPlan: entries, offset: 6).subtitle)
    }

    /// #131 visual review P1: three columns at standard sizes, two at XXXL, one at accessibility sizes.
    func testMetricGridColumns() {
        XCTAssertEqual(MetricGrid.columns(for: .large), 3)
        XCTAssertEqual(MetricGrid.columns(for: .xxxLarge), 2)
        XCTAssertEqual(MetricGrid.columns(for: .accessibility1), 1)
        XCTAssertEqual(MetricGrid.columns(for: .accessibility5), 1)
    }

    /// The chart's minute axis (Figma `645:807` "0 10 20 34 min", `645:1407` "0 15 30 45 min").
    func testChartTicks() {
        XCTAssertEqual(StructureChart.ticks(totalMinutes: 34), [0, 10, 20, 34])
        XCTAssertEqual(StructureChart.ticks(totalMinutes: 45), [0, 15, 30, 45])
    }
}
