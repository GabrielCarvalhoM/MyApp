import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #163 B2/B3/I13/I14/P18 on Hoje, replaying the real engine's captures: the day focus of #146 (`575:2151`), Day-Based Training of #147
/// (no time of day anywhere, no ordinal), the eve of week 1 (`576:2363`), "Como voltar" (`805:410` / `805:492`) and the phase names.
@MainActor
final class TodayFocusTests: XCTestCase {
    private func plan(_ name: String) throws -> PlanView { try Repo.store.decode(PlanView.self, name, at: "view") }
    private func build(_ p: PlanView, focus: String? = nil, logged: LoggedEntries? = nil) -> TodayContent {
        TodayContent.build(plan: p, logged: logged, presentation: nil, weekPlan: nil, holdLayout: true, focus: focus) { Scenario.today.startability(of: $0) }
    }
    private static let slotWords = ["manhã", "tarde", "noite", "morning", "evening", "mañana", "horário", "1º", "2º"]
    private func assertNoSlot(_ texts: [String], file: StaticString = #filePath, line: UInt = #line) {
        for t in texts { for w in Self.slotWords { XCTAssertFalse(t.lowercased().contains(w), "\(t) names \(w)", file: file, line: line) } }
    }

    // MARK: B3 day focus (#146)

    func testTodayIsTheDefaultFocus() throws {
        let c = build(try plan("13-plan-w1"))
        XCTAssertFalse(c.awayFromToday)
        XCTAssertEqual(c.days.filter(\.isFocused).map(\.date), ["2026-11-22"])
        XCTAssertNil(c.focusAction, "today keeps its own start and 'Ver o treino'")
        XCTAssertEqual(c.next?.session.id, "w0-run-d6")
    }

    func testAnotherDayTakesTheHeadlineAndNeverStarts() throws {
        let p = try plan("13-plan-w1")
        let c = build(p, focus: "2026-11-21")   // Saturday: run and strength, planned
        XCTAssertTrue(c.awayFromToday)
        XCTAssertEqual(c.days.filter(\.isFocused).map(\.date), ["2026-11-21"])
        XCTAssertEqual(c.days.first { $0.isToday }?.isFocused, false, "today stays marked, not focused")
        XCTAssertNil(c.next, "no start from another day")
        XCTAssertNil(c.startability)
        XCTAssertEqual(c.header, Fmt.longDay("2026-11-21"))
        let titles = c.days.first { $0.isFocused }!.marks.map { $0.title.lowercased(with: Fmt.locale) }
        XCTAssertEqual(c.heroLead, L.f("today.focus.day.past", Fmt.weekdayName("2026-11-21").capitalizedFirst, L.f("today.focus.pair", titles[0], titles[1])))
        XCTAssertEqual(c.summary, L.t("today.focus.hint"))
        XCTAssertEqual(c.focusAction?.title, L.f("today.focus.view", Fmt.weekdayName("2026-11-21")))
        XCTAssertEqual(c.focusAction?.session.id, "w0-run-d5", "run first: a representation, not a time of day")
        XCTAssertEqual(c.focusAction?.primary, false)
        XCTAssertEqual(c.weekLabel, L.f("today.focus.label", Fmt.weekdayName("2026-11-21").capitalizedFirst, L.t("today.card.planned").lowercased(with: Fmt.locale)))
    }

    func testARestDayInFocusHasNoAction() throws {
        let c = build(try plan("13-plan-w1"), focus: "2026-11-16")   // Monday: no session
        XCTAssertTrue(c.awayFromToday)
        XCTAssertEqual(c.heroLead, L.f("today.focus.rest.past", Fmt.weekdayName("2026-11-16").capitalizedFirst))
        XCTAssertEqual(c.heroRest, "")
        XCTAssertNil(c.focusAction)
        XCTAssertNil(c.body)
    }

    func testFocusingTodayOrADayOutsideTheWeekIsTheDefault() throws {
        let p = try plan("13-plan-w1")
        XCTAssertEqual(build(p, focus: "2026-11-22"), build(p))
        XCTAssertEqual(build(p, focus: "2026-12-01"), build(p), "a day the week does not hold is never invented")
    }

    func testAHoldKeepsItsHeadlineWhateverTheFocus() throws {
        let p = try plan("plan-blocked-urgent")
        let c = build(p, focus: p.week?.sessions.first?.date)
        XCTAssertFalse(c.awayFromToday, "under a hold nothing but the hold is in focus")
        XCTAssertEqual(c.heroRest, L.t("today.hero.urgent.interim"))
        XCTAssertNil(c.focusAction)
    }

    func testFocusIsReadOnly() throws {
        // Looking at a day returns content; the plan it was built from is untouched (no write, no replan: the build is pure).
        let p = try plan("13-plan-w1")
        _ = build(p, focus: "2026-11-19")
        XCTAssertEqual(p, try plan("13-plan-w1"))
    }

    // MARK: B2 Day-Based Training (#147)

    func testNoTimeOfDayOrOrdinalOnHoje() throws {
        let p = try plan("13-plan-w1")
        XCTAssertTrue(p.week?.sessions.contains { $0.turn != nil } == true, "the engine still sends turns: the screen drops them")
        for focus in [nil, "2026-11-21", "2026-11-17"] as [String?] {
            let c = build(p, focus: focus)
            assertNoSlot([c.header, c.heroLead, c.heroRest, c.weekLabel, c.body ?? "", c.focusAction?.title ?? ""] + c.days.flatMap(\.marks).map(\.label))
        }
    }

    func testTwoSessionsOfADayAreRunThenStrength() throws {
        let sat = build(try plan("13-plan-w1")).days.first { $0.date == "2026-11-21" }
        XCTAssertEqual(sat?.marks.map(\.sport), [.run, .strength])
    }

    // MARK: I13 eve of week 1 (`576:2363`)

    func testTheEveFocusesTheFirstTrainingDay() throws {
        let p = try plan("02-plan-w0")   // today Saturday 14, week from Monday 16, first session Tuesday 17
        let c = build(p)
        XCTAssertFalse(c.awayFromToday)
        XCTAssertEqual(c.days.filter(\.isFocused).map(\.date), ["2026-11-17"])
        // #175 A: the plan's real first day (Monday 16), not its first training day; the first session names its own day.
        XCTAssertEqual(c.heroLead, L.f("today.hero.beforeStart", PlanStart.day("2026-11-16")))
        XCTAssertEqual(c.heroRest, L.f("today.hero.beforeStart.first", c.days.first { !$0.isRest }!.marks[0].title.lowercased(with: Fmt.locale),
                                       Fmt.weekdayName("2026-11-17")))
        XCTAssertEqual(c.weekLabel, L.f("today.focus.first", Fmt.weekdayName("2026-11-17").capitalizedFirst))
        XCTAssertEqual(c.focusAction?.primary, true)
        XCTAssertEqual(c.focusAction?.session.id, "w0-run-d1")
        XCTAssertNil(c.next)
        assertNoSlot([c.heroLead, c.heroRest, c.weekLabel])
    }

    func testTomorrowIsNamed() {
        XCTAssertTrue(TodayContent.isTomorrow("2026-11-16", today: "2026-11-15"))
        XCTAssertFalse(TodayContent.isTomorrow("2026-11-17", today: "2026-11-15"))
        XCTAssertTrue(TodayContent.isTomorrow("2027-01-01", today: "2026-12-31"))
    }

    // MARK: I14 "Como voltar" only from the engine's exit

    func testHowBackFollowsTheEnginesExit() throws {
        XCTAssertTrue(HoldPanel.showsHowBack(try plan("plan-blocked-urgent")))
        XCTAssertTrue(HoldPanel.showsHowBack(try plan("17-plan-blocked")))
        XCTAssertFalse(HoldPanel.showsHowBack(try plan("13-plan-w1")), "no hold, no card")
    }

    // MARK: P18 phase names once

    func testARepeatedPhaseIsNamedOnce() {
        let phases = ["BUILD", "BUILD", "CONSOLIDATION", "BUILD", "BUILD", "TAPER"].enumerated().map { i, code in
            TodayContent.Phase(id: i, name: L.code("phase", Code(raw: code)), timing: i < 3 ? -1 : i == 3 ? 0 : 1)
        }
        let geo = PhaseTrackGeometry(phases: phases)
        XCTAssertEqual(geo.groups.count, 4)
        XCTAssertEqual(geo.labelled.map(\.name), [L.code("phase", Code(raw: "CONSOLIDATION")), L.code("phase", Code(raw: "BUILD")), L.code("phase", Code(raw: "TAPER"))])
        XCTAssertEqual(geo.labelled.first { $0.name == L.code("phase", Code(raw: "BUILD")) }?.current, true, "named under the current run of weeks")
        let frames = geo.labelFrames(sizes: geo.labelled.map { _ in CGSize(width: 60, height: 12) }, width: 313)
        XCTAssertEqual(Set(frames.map(\.minY)), [0], "one row")
    }
}
