import XCTest

/// #163 on Hoje (fixture composition, engine captures): the day focus of #146 (Figma 20 `575:2151`), no time of day anywhere (#147), the
/// eve of week 1 (`576:2363`), the change waiting inline (`575:1671`) and "Como voltar" under a hold (72 `805:410`, `805:492`).
/// Screenshots named "i163 <node> …" are the evidence captures (exported in light and dark by the increment's capture script).
final class TodayFocusUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor private func anyLabel(_ app: XCUIApplication, containing text: String) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch.exists
    }
    @MainActor private func assertNoTimeOfDay(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        for w in ["manhã", "noite", "à tarde", "horário combinado"] {
            XCTAssertFalse(anyLabel(app, containing: w), "\(screen) names \(w)", file: file, line: line)
        }
    }

    /// Tap Saturday: the headline, the panel and the action speak of Saturday; nothing starts; "Voltar para hoje" restores today.
    @MainActor
    func testTapAnotherDayThenBackToToday() {
        let app = launch("today")
        XCTAssertTrue(app.buttons["today-start"].waitForExistence(timeout: 10))
        XCTAssertFalse(el(app, "today-back-to-today").exists)
        attach(app, "i163 508-69 hoje padrão")
        app.buttons["week-day-2026-11-21"].tap()
        XCTAssertTrue(el(app, "today-back-to-today").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "today-headline").label.hasPrefix("Sábado foi dia de"), el(app, "today-headline").label)
        XCTAssertFalse(app.buttons["today-start"].exists, "no start from another day")
        let view = app.buttons["today-focus-view"]
        XCTAssertTrue(view.exists)
        XCTAssertEqual(view.label, "Ver o treino de sábado")
        XCTAssertTrue(anyLabel(app, containing: "Toque em outro dia para trocar o foco"))
        assertNoTimeOfDay(app, "Hoje, sábado em foco")
        attach(app, "i163 575-2151 outro dia em foco")
        el(app, "today-back-to-today").tap()
        XCTAssertTrue(app.buttons["today-start"].waitForExistence(timeout: 5))
        XCTAssertFalse(el(app, "today-back-to-today").exists)
        app.buttons["week-day-2026-11-21"].tap()
        let again = app.buttons["today-focus-view"]
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        scrollClearOfTabBar(app, again)
        again.tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        assertNoTimeOfDay(app, "Treino planejado")
    }

    /// #177: a horizontal drag scrolls the strip (every day of the week can be seen), also when it starts on a narrow panel; only a tap
    /// changes the focus (QRE #190 P3-1).
    @MainActor
    func testSwipeScrollsTheStripWithoutMovingTheFocus() {
        let app = launch("today")
        let monday = el(app, "week-panel-2026-11-16"), wednesday = el(app, "week-panel-2026-11-18")
        XCTAssertTrue(wednesday.waitForExistence(timeout: 10))
        let before = monday.frame.minX
        // A drag from a narrow panel (Wednesday), not from the wide one.
        wednesday.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: wednesday.coordinate(withNormalizedOffset: CGVector(dx: 6, dy: 0.3)))
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in monday.frame.minX > before + 20 }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 5), .completed, "the strip scrolled")
        XCTAssertFalse(el(app, "today-back-to-today").exists, "a drag never changes the focus")
        XCTAssertTrue(app.buttons["today-start"].exists)
    }

    /// #147: Hoje, the Plano rows and a session detail never name a time of day.
    @MainActor
    func testNoTimeOfDayOnHojePlanAndSession() {
        let app = launch("today")
        XCTAssertTrue(el(app, "today-headline").waitForExistence(timeout: 10))
        assertNoTimeOfDay(app, "Hoje")
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "plan-summary").waitForExistence(timeout: 10))
        assertNoTimeOfDay(app, "Plano")
        attach(app, "i163 plano sem turno")
        let row = app.buttons["plan-session-w0-str-d5"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Saturday's strength row (QRE #167 P3: asserted, never skipped)")
        XCTAssertTrue(scrollClearOfTabBar(app, row))
        row.tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        assertNoTimeOfDay(app, "Treino de força")
    }

    /// The eve of week 1: the first training day is in the wide panel and "Ver o treino de …" opens it; nothing starts.
    @MainActor
    func testTheEveOfWeekOne() {
        let app = launch("first-week")
        let view = app.buttons["today-focus-view"]
        XCTAssertTrue(view.waitForExistence(timeout: 10))
        XCTAssertEqual(view.label, "Ver o treino de terça-feira")
        XCTAssertFalse(app.buttons["today-start"].exists)
        XCTAssertTrue(anyLabel(app, containing: "primeiro treino"))
        assertNoTimeOfDay(app, "Véspera")
        attach(app, "i163 576-2363 véspera da semana 1")
        view.tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
    }

    /// The change waiting, inline: before and after from the engine's pending plan, "Aceitar mudança" answers it once.
    @MainActor
    func testTheChangeWaitingIsAnsweredOnHoje() {
        let app = launch("pending")
        let card = el(app, "today-change")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertTrue(anyLabel(app, containing: "Sugestão · aguarda você"))
        XCTAssertTrue(anyLabel(app, containing: "Longão"))
        XCTAssertFalse(app.buttons["Ver a proposta"].exists, "the banner is replaced by the card")
        XCTAssertTrue(anyLabel(app, containing: "plano em vigor"))
        assertNoTimeOfDay(app, "Mudança aguardando")
        attach(app, "i163 575-1671 mudança aguardando você")
        let accept = app.buttons["today-change-accept"]
        scrollClearOfTabBar(app, accept)
        XCTAssertTrue(accept.isEnabled)
        accept.tap()
        XCTAssertTrue(el(app, "today-change-accepted").waitForExistence(timeout: 10))
    }

    /// Under a hold whose exit is the readiness declaration: "Como voltar" before the actions.
    @MainActor
    func testHowBackUnderAHold() {
        for (scenario, node) in [("blocked", "805-410"), ("blocked-urgent", "805-492")] {
            let app = launch(scenario)
            let how = el(app, "hold-how-back")
            XCTAssertTrue(how.waitForExistence(timeout: 10), scenario)
            XCTAssertTrue(anyLabel(app, containing: "Como voltar"), scenario)
            let declare = app.buttons["hold-declare"]
            scrollClearOfTabBar(app, declare)
            XCTAssertLessThan(how.frame.minY, declare.frame.minY, "\(scenario): the card before the actions")
            XCTAssertFalse(el(app, "today-back-to-today").exists, "no day focus under a hold")
            attach(app, "i163 \(node) como voltar")
            app.terminate()
        }
    }
}
