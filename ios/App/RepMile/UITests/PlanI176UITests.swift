import XCTest

/// #176 / #177 (Founder's iPhone test, 01/12; fixture composition, engine captures): the Plano ring with one strength block per session
/// (Figma 30 `509:115`), the light up to the top, Mês with its note and card (`596:1403`, `596:1812`), the week in course before the plan's
/// first day, Fases built from its frame (`596:2125`), and Hoje's strip that scrolls and swaps the wide panel (`575:2151`).
/// Screenshots named "i176 <node> …" are the evidence captures (exported in light and dark by the increment's capture script).
final class PlanI176UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    /// Waits until `condition` holds (polled), instead of a fixed sleep (QRE #190 P3-1).
    @MainActor @discardableResult
    private func waitUntil(_ timeout: TimeInterval = 5, _ condition: @escaping () -> Bool) -> Bool {
        let e = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)
        return XCTWaiter.wait(for: [e], timeout: timeout) == .completed
    }
    @MainActor private func attach(_ app: XCUIApplication, _ name: String) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: 0.8)   // let an animation or a scroll come to rest
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    /// Ring and top: the week segment opens with the ring; Mês shows the note, the legend and "No plano até hoje"; the race month shows
    /// the race note and "Rumo à prova".
    @MainActor
    func testWeekRingAndMonthNoteAndCards() {
        let app = launch("today")
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "plan-summary").waitForExistence(timeout: 10))
        attach(app, "i176 509-115 semana anel e topo")
        app.buttons["plan-segment-month"].tap()
        let note = el(app, "plan-month-note")
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        XCTAssertTrue(note.label.hasPrefix("Semanas 2 a 3 são provisórias"), note.label)
        attach(app, "i176 596-1403 mes")
        let card = el(app, "plan-month-card")
        XCTAssertTrue(card.exists)
        XCTAssertTrue(card.label.contains("No plano até hoje"), card.label)
        XCTAssertTrue(card.label.contains("sessões feitas"), card.label)
        XCTAssertTrue(scrollClearOfTabBar(app, card))
        attach(app, "i176 596-1403 mes, no plano até hoje")
        app.swipeDown(); app.swipeDown()
        for _ in 0..<3 { app.buttons["plan-month-next"].tap() }
        XCTAssertTrue(el(app, "plan-month-title").label.hasPrefix("Fevereiro"), el(app, "plan-month-title").label)
        XCTAssertTrue(el(app, "plan-month-note").label.hasPrefix("Domingo 7: prova de 10 km"), el(app, "plan-month-note").label)
        let race = el(app, "plan-month-card")
        XCTAssertTrue(race.label.contains("Rumo à prova"), race.label)
        XCTAssertTrue(race.label.contains("Faltam 77 dias"), race.label)
        attach(app, "i176 596-1812 mes da prova")
    }

    /// The week in course before the plan's first day (the engine starts a plan on the next Monday, `race29`: today 1 Dec, week 1 from
    /// 7 Dec): the band is drawn with the marks' baseline under every day, as the other weeks, and no session is invented there.
    @MainActor
    func testTheWeekInCourseBeforeThePlanStartsKeepsTheDayMarksBaseline() {
        let app = launch("race29-onboarded")
        app.buttons["tab-plan"].tap()
        app.buttons["plan-segment-month"].tap()
        let row = el(app, "plan-month-current-week")
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(row.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'Corrida' OR label CONTAINS[c] 'Força'")).count, 0,
                       "nothing is planned before the plan's first day: no session is read aloud there")
        attach(app, "i176 596-1403 semana atual antes do plano")
        // QRE #190 P2-2: January holds the race and the weeks the engine plans after it: the short race note, the taper to the race week.
        app.buttons["plan-month-next"].tap()
        XCTAssertTrue(waitUntil { self.el(app, "plan-month-title").label.hasPrefix("Janeiro") }, el(app, "plan-month-title").label)
        XCTAssertEqual(el(app, "plan-month-note").label, "Terça 5: prova de 10 km.")
        let card = el(app, "plan-month-card")
        XCTAssertTrue(card.label.contains("Faltam 35 dias"), card.label)
        attach(app, "i176 596-1812 janeiro race29")
        XCTAssertTrue(scrollClearOfTabBar(app, card))
        XCTAssertTrue(card.label.contains("200, 94 e 80"), card.label)
        attach(app, "i176 596-1812 janeiro race29, rumo à prova")
        // QRE #190 P2-1: before the first day, Fases says when it starts and shows no week "Em curso", no phase "Agora".
        app.swipeDown(); app.swipeDown()
        app.buttons["plan-segment-phases"].tap()
        XCTAssertTrue(el(app, "plan-phases-intro").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "plan-phases-intro").label.hasPrefix("Começa em 7 de dezembro."), el(app, "plan-phases-intro").label)
        XCTAssertEqual(el(app, "plan-phases-headline").label, "5 semanas, 4 fases.")
        let first = el(app, "plan-phases-week-0")
        XCTAssertTrue(scrollClearOfTabBar(app, first))
        XCTAssertFalse(first.label.contains("Em curso"), first.label)
        XCTAssertTrue(first.label.contains("provisória"), first.label)
        XCTAssertFalse(app.staticTexts["Agora"].exists, "no phase is 'Agora' before the start")
        attach(app, "i176 596-2125 fases antes do início race29")
    }

    /// `509:351` "Fases até a prova" on the Semana ends at the race week (race29: the 10K on 5 Jan; the engine plans three weeks after it).
    @MainActor
    func testWeekChartEndsAtTheRaceWeek() {
        let app = launch("race29-onboarded")
        app.buttons["tab-plan"].tap()
        let chart = el(app, "plan-phases")
        XCTAssertTrue(chart.waitForExistence(timeout: 10))
        XCTAssertTrue(scrollClearOfTabBar(app, chart))
        attach(app, "i176 509-351 semana fases até a prova race29")
        func bars(_ day: String) -> Int { chart.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", day)).count }
        XCTAssertGreaterThan(bars("4 "), 0, "the race week (4 Jan) is the last bar")
        for day in ["11 ", "18 ", "25 "] { XCTAssertEqual(bars(day), 0, "no bar for the week of \(day)Jan, after the race") }
    }

    /// #181 (Figma 31 `644:545`, Superior): the engine's upper-body session (race29 capture) names every exercise by its popular pt-BR
    /// name; no catalogue id (`db-floor-press`, `one-arm-db-row`, `dead-bug`) reaches the screen.
    @MainActor
    func testStrengthSessionShowsPopularExerciseNames() {
        let app = launch("race29-onboarded")
        app.buttons["tab-plan"].tap()
        let row = app.buttons["plan-session-w0-str-d2"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(scrollClearOfTabBar(app, row))
        row.tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        func shown(_ text: String) -> Bool { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.exists }
        for name in ["Supino com halteres", "Remada com halter", "Supino no chão com halteres", "Remada serrote"] {
            let e = app.staticTexts[name]
            if !e.exists { _ = scrollClearOfTabBar(app, e) }
            XCTAssertTrue(e.exists, name)
        }
        attach(app, "i181 644-545 força nomes populares")
        let deadBug = app.staticTexts["Dead bug"]
        XCTAssertTrue(scrollClearOfTabBar(app, deadBug), "dead-bug reads 'Dead bug' (Founder Decision card #194, provisional)")
        for id in ["db-bench-press", "db-row", "db-floor-press", "one-arm-db-row", "dead-bug"] { XCTAssertFalse(shown(id), "\(id) on screen") }
        attach(app, "i181 644-545 força nomes populares, fim")
    }

    /// Fases (`596:2125`): the plan to the race, the volume card, the phases with their weeks, the race row and "Como o plano avança".
    @MainActor
    func testPhasesTabIsBuiltFromItsFrame() {
        let app = launch("today")
        app.buttons["tab-plan"].tap()
        app.buttons["plan-segment-phases"].tap()
        let headline = el(app, "plan-phases-headline")
        XCTAssertTrue(headline.waitForExistence(timeout: 5))
        XCTAssertEqual(headline.label, "12 semanas, 6 fases. Você está na primeira semana.")
        XCTAssertEqual(el(app, "plan-phases-race").label.uppercased(), "PROVA DE 10 KM · DOM 7 FEV")
        XCTAssertTrue(el(app, "plan-phases").exists, "the volume card")
        attach(app, "i176 596-2125 fases topo")
        let current = el(app, "plan-phases-week-0")
        XCTAssertTrue(scrollClearOfTabBar(app, current))
        XCTAssertTrue(current.label.contains("Em curso"), current.label)
        attach(app, "i176 596-2125 fases semanas")
        let ahead = el(app, "plan-phases-week-3")
        XCTAssertTrue(scrollClearOfTabBar(app, ahead))
        XCTAssertTrue(ahead.label.contains("provisória"), ahead.label)
        let raceRow = el(app, "plan-phases-race-row")
        XCTAssertTrue(scrollClearOfTabBar(app, raceRow))
        XCTAssertTrue(raceRow.label.contains("Prova de 10 km"), raceRow.label)
        let how = el(app, "plan-phases-how")
        XCTAssertTrue(scrollClearOfTabBar(app, how))
        XCTAssertTrue(how.label.contains("Como o plano avança"), how.label)
        attach(app, "i176 596-2125 fases prova e como avança")
    }

    /// #177 (`575:2151`): a tap on another day shrinks the wide panel and widens the tapped one (the same panels, 190 and 40 pt); the
    /// strip scrolls on its own so every day can be seen, without changing the focus.
    @MainActor
    func testHeroSwapsTheWidePanelAndScrollsEveryDay() {
        let app = launch("today")    // today is Sunday 22 Nov, the week's last day
        let today = el(app, "week-panel-2026-11-22"), saturday = el(app, "week-panel-2026-11-21"), monday = el(app, "week-panel-2026-11-16")
        XCTAssertTrue(today.waitForExistence(timeout: 10))
        XCTAssertEqual(today.frame.width, 190, accuracy: 2)
        XCTAssertEqual(saturday.frame.width, 40, accuracy: 2)
        app.buttons["week-day-2026-11-21"].tap()
        XCTAssertTrue(el(app, "today-back-to-today").waitForExistence(timeout: 5))
        XCTAssertTrue(waitUntil { abs(saturday.frame.width - 190) < 2 && abs(today.frame.width - 40) < 2 }, "the swap settles")
        XCTAssertTrue(saturday.isSelected, "VoiceOver hears the focused panel as selected (QRE #190 P3-2)")
        XCTAssertFalse(today.isSelected)
        XCTAssertEqual(saturday.frame.width, 190, accuracy: 2, "the tapped day widens")
        XCTAssertEqual(today.frame.width, 40, accuracy: 2, "the day that was wide shrinks")
        let screen = app.windows.firstMatch.frame
        XCTAssertEqual(saturday.frame.midX, screen.midX, accuracy: 4, "the new focus scrolls to the centre")
        attach(app, "i177 575-2151 sábado em foco")
        // Monday is off screen on the left; scrolling the strip brings it in and the focus stays on Saturday.
        XCTAssertLessThan(monday.frame.minX, screen.minX + 1)
        // A drag from a narrow panel (Thursday) scrolls the strip back to Monday.
        let thursday = el(app, "week-panel-2026-11-19")
        for _ in 0..<3 where monday.frame.minX < screen.minX - 1 {
            thursday.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
                .press(forDuration: 0.05, thenDragTo: thursday.coordinate(withNormalizedOffset: CGVector(dx: 8, dy: 0.3)))
            waitUntil(2) { monday.frame.minX >= screen.minX - 1 }
        }
        XCTAssertGreaterThanOrEqual(monday.frame.minX, screen.minX - 1, "the first day comes into view by scrolling")
        XCTAssertTrue(el(app, "today-back-to-today").exists, "scrolling never changes the focus")
        XCTAssertTrue(el(app, "today-headline").label.hasPrefix("Sábado"), el(app, "today-headline").label)
        attach(app, "i177 575-2151 faixa rolada até segunda")
    }
}
