import XCTest

/// #102: every Plano / Treino planejado / Adaptações state this increment fixed is reached by identifiers only and renders, with a named
/// screenshot of each (the evidence the `visual-ux-reviewer` compares with the Figma node in the name). By default it runs in PT-BR at the
/// default text size in the simulator's appearance; `TEST_RUNNER_REPMILE_LANG` (pt-BR, en, es) and `TEST_RUNNER_REPMILE_TEXT_SIZE`
/// (a UIContentSizeCategory raw value, e.g. UICTContentSizeCategoryAccessibilityL) re-run it for the other captures. Nothing here reads copy.
final class PlanCapturesUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private var lang: String { ProcessInfo.processInfo.environment["REPMILE_LANG"].flatMap { $0.isEmpty ? nil : $0 } ?? "pt-BR" }
    private var textSize: String? { ProcessInfo.processInfo.environment["REPMILE_TEXT_SIZE"].flatMap { $0.isEmpty ? nil : $0 } }
    private var tag: String {
        let mode = XCUIDevice.shared.appearance == .dark ? "escuro" : "claro"
        return [lang, mode, textSize.map { $0.replacingOccurrences(of: "UICTContentSizeCategory", with: "") }].compactMap { $0 }.joined(separator: "-")
    }

    @MainActor
    private func launch(_ scenario: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        let locale = ["pt-BR": "pt_BR", "en": "en_US", "es": "es_ES"][lang] ?? "pt_BR"
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(\(lang))", "-AppleLocale", locale]
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launchArguments += extra
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "i102 \(name) · \(tag)"; a.lifetime = .keepAlways; add(a)
    }
    /// Lets an animation or a scroll come to rest before a capture (the screenshot must show the settled state).
    private func settle() { Thread.sleep(forTimeInterval: 1.0) }

    /// Scrolls until `id` is no longer on screen (a real scroll: the capture after it differs from the top).
    @MainActor
    private func scrollPast(_ app: XCUIApplication, _ id: String) {
        let e = el(app, id)
        var tries = 0
        while e.exists && e.isHittable && tries < 6 { app.swipeUp(); tries += 1 }
        XCTAssertFalse(e.exists && e.isHittable, "\(id) scrolled away")
        settle()
    }

    @MainActor
    private func reach(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 10) -> XCUIElement {
        let e = el(app, id)
        XCTAssertTrue(e.waitForExistence(timeout: timeout), id)
        scrollToReach(app, e)
        return e
    }

    /// Before a tap only (captures keep `reach`'s framing): at XXXL a hittable element can still have its centre under the visible tab bar,
    /// where the tap lands on the bar, so scroll until the tap point is clear of it.
    @MainActor
    private func reachForTap(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let e = reach(app, id)
        let bar = app.buttons["tab-today"]
        var tries = 0
        while bar.isHittable && e.exists && e.frame.midY > bar.frame.minY && tries < 3 { app.swipeUp(); tries += 1 }
        return e
    }

    @MainActor
    func testPlanWeekStates() {
        var app = launch("today")
        app.buttons["tab-plan"].tap()
        _ = reach(app, "plan-summary"); shot(app, "30 509-115 semana")
        _ = reach(app, "plan-move-hint"); shot(app, "30 509-115 semana (abaixo da dobra)")
        let phases = reach(app, "plan-phases"); shot(app, "30 509-115 semana (fases)")
        // The phase row scrolls: its last phases (Polimento, Semana da prova) are reached by a real horizontal scroll.
        phases.swipeLeft(); phases.swipeLeft()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@ OR label == %@ OR label == %@", "Polimento", "Taper", "Afinamiento")).firstMatch
                        .waitForExistence(timeout: 3))
        settle(); shot(app, "30 509-115 semana (fases, fim)")
        app.terminate()
        app = launch("today")
        app.buttons["tab-plan"].tap()
        _ = reach(app, "plan-summary")
        app.buttons["plan-week-next"].tap()
        _ = reach(app, "plan-week-ahead", timeout: 5); shot(app, "30 592-480 semana provisoria")
        app.terminate()

        app = launch("returning")
        app.buttons["tab-plan"].tap()
        _ = reach(app, "plan-summary")
        app.buttons["plan-week-prev"].tap()
        _ = reach(app, "plan-week-back", timeout: 5); shot(app, "30 592-820 semana fechada (topo)")
        _ = reach(app, "plan-week-past", timeout: 5); shot(app, "30 592-820 semana fechada (rodape)")
        app.terminate()

        app = launch("week-done")
        app.buttons["tab-plan"].tap()
        _ = reach(app, "plan-session-w0-run-d3"); shot(app, "30 592-109 nao feita")
        app.terminate()
        // #98: the detail by route (at large text sizes the row can sit under the tab bar, where a tap would land on the bar).
        app = launch("week-done", extra: ["-route", "session/w0-run-d3"])
        _ = reach(app, "session-missed"); shot(app, "31 645-807 nao feito")
        scrollPast(app, "session-metric-0"); shot(app, "31 645-807 nao feito (abaixo da dobra)")
    }

    @MainActor
    func testPlanMonthAndHoldAndProvisional() {
        var app = launch("today")
        app.buttons["tab-plan"].tap()
        app.buttons["plan-segment-month"].tap()
        _ = reach(app, "plan-month", timeout: 5); shot(app, "30 596-1403 mes")
        app.buttons["plan-month-next"].tap()
        _ = reach(app, "plan-month-back", timeout: 5); shot(app, "30 596-1812 mes navegado")
        app.terminate()

        app = launch("blocked")
        app.buttons["tab-plan"].tap()
        _ = reach(app, "plan-paused"); shot(app, "30 598-2705 pausado")
        _ = reach(app, "plan-paused-declare-STRENGTH"); shot(app, "30 598-2705 pausado (como voltar)")
        app.terminate()
        app = launch("blocked", extra: ["-route", "session/w1-run-d1"])   // #98: Hoje under a hold leads with the hold panel (#99)
        _ = reach(app, "session-held-card", timeout: 5); shot(app, "31 645-749 retido")
        _ = reach(app, "session-held-declare"); shot(app, "31 645-749 retido (declarar)")
        app.terminate()

        app = launch("needs-input")
        app.buttons["tab-plan"].tap()
        reachForTap(app, "plan-session-w0-run-d6").tap()
        _ = reach(app, "session-provisional", timeout: 5); shot(app, "31 645-1407 provisoria")
        scrollPast(app, "session-metric-0"); shot(app, "31 645-1407 provisoria (abaixo da dobra)")
        app.swipeUp(); app.swipeUp(); settle(); shot(app, "31 645-1407 provisoria (fim)")
    }

    @MainActor
    func testAdaptationEntryConditionsAndKept() {
        let app = launch("today")
        reachForTap(app, "today-changed").tap()
        _ = reach(app, "sheet-changes", timeout: 5); shot(app, "72 805-2 algo mudou")
        app.buttons["changes-not-feeling"].tap()
        _ = reach(app, "flow-not-feeling-100", timeout: 5)
        app.buttons["condition-UNUSUAL_FATIGUE"].tap()
        XCTAssertTrue(app.buttons["condition-UNUSUAL_FATIGUE"].isSelected)
        settle(); shot(app, "72 843-1631 o que esta acontecendo")   // settled: the selected disc after the tap animation
        app.buttons["condition-MINOR_DISCOMFORT"].tap()
        app.buttons["nf-continue"].tap()
        _ = reach(app, "signs-9", timeout: 5)
        for sign in ["feverOrChills", "chestPainPressureOrTightness", "breathlessAtRest", "palpitationsAtRest", "faintingOrDizziness",
                     "painThatChangesMovement", "swelling", "injuryFromFallOrImpact", "gettingWorse"] {
            let b = app.buttons["sign-\(sign)-no"]
            scrollToReach(app, b); b.tap()
        }
        shot(app, "72 843-1751 sinais (lista)")
        answerReportScreen(app)
        let send = app.buttons["nf-send"]
        scrollToReach(app, send); send.tap()
        _ = reach(app, "nf-kept", timeout: 5); shot(app, "72 805-354 plano mantido")
    }
}
