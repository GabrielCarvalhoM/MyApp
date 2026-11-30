import XCTest

/// Plano (30), Treino planejado (31) and "não posso neste dia" (GAP-09) on the dedicated simulator.
final class PlanAndSessionTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ scenario: String, extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    @MainActor
    private func anyLabel(_ app: XCUIApplication, containing text: String) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.exists
    }

    @MainActor
    func testPlanWeekNavigationAndSegments() {
        let app = launch("today")
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-summary"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Semana 1 de 12'")).firstMatch.exists)
        attach(app, "Plano — semana (today)")
        app.buttons["Próxima semana"].tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Semana 2 de 12'")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["plan-segment-phases"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-phases"].waitForExistence(timeout: 5))
        attach(app, "Plano — fases")
        app.buttons["plan-segment-month"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-month"].waitForExistence(timeout: 5))
        attach(app, "Plano — mês")
    }

    @MainActor
    func testRunSessionDetailShowsEngineStepsAndStarts() {
        let app = launch("today")
        app.buttons["today-view-session"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["session-steps"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["80 min"].exists)
        attach(app, "Treino planejado — longão (643:317)")
        XCTAssertTrue(app.buttons["session-start"].isEnabled)
    }

    @MainActor
    func testStrengthSessionDetailShowsPrescribedLoadsOnly() {
        let app = launch("first-week")
        app.buttons["tab-plan"].tap()
        let row = app.buttons["plan-session-w0-str-d2"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["session-exercises"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'carga a estabelecer'")).firstMatch.exists)
        attach(app, "Treino planejado — força, carga a estabelecer (730:…)")
    }

    /// #58: the proposal is the one re-read after the write. "pending" reads the engine's captured proposal (its run sessions are on screen),
    /// so it can be confirmed. (Before #58 this ran on "today", whose re-read has no proposal rows: it confirmed a change nobody could see.)
    @MainActor
    func testCantThisDayProposesAndConfirms() {
        let app = launch("pending")
        app.buttons["tab-plan"].tap()
        let row = app.buttons["plan-session-w0-run-d3"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let cant = app.buttons["session-cant-this-day"]
        XCTAssertTrue(cant.waitForExistence(timeout: 10))
        cant.tap()
        let send = app.buttons["move-send"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled, "the day carries the eligibility screen (#72): unanswered, nothing is sent")
        answerReportScreen(app)
        scrollToReach(app, send)
        send.tap()
        let accept = app.buttons["move-accept"]
        XCTAssertTrue(accept.waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["move-proposal-unavailable"].exists, "the proposal's rows are on screen")
        attach(app, "Mover — proposta aguardando confirmação")
        accept.tap()
        XCTAssertTrue(app.staticTexts["Plano atualizado."].waitForExistence(timeout: 5))
    }

    /// #58: "today" re-reads a presentation with no proposal rows: "Confirmar a mudança" stays off and the fallback says why.
    @MainActor
    func testCantThisDayWithNoVisibleProposalCannotBeConfirmed() {
        let app = launch("today")
        app.buttons["today-view-session"].tap()
        let cant = app.buttons["session-cant-this-day"]
        XCTAssertTrue(cant.waitForExistence(timeout: 10))
        cant.tap()
        answerReportScreen(app)
        let send = app.buttons["move-send"]
        scrollToReach(app, send)
        send.tap()
        XCTAssertTrue(app.descendants(matching: .any)["move-proposal-unavailable"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["A mudança ainda não está disponível para revisar."].exists)
        let accept = app.buttons["move-accept"]
        XCTAssertTrue(accept.exists)
        XCTAssertFalse(accept.isEnabled, "never an invisible change confirmed")
        attach(app, "Mover — proposta sem linhas para revisar")
    }

    /// #102 (Figma 31 `645:749`): under a clinical hold the session is "Retido", no steps, no start; the way back is the declaration.
    @MainActor
    func testBlockedSessionDetailShowsNoStepsOrStart() {
        let app = launch("blocked", extra: ["-route", "session/w1-run-d1"])   // #98: Hoje under a hold leads with the hold panel (#99)
        XCTAssertTrue(app.descendants(matching: .any)["screen-session"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["session-held-card"].exists)
        XCTAssertTrue(app.staticTexts["Retido"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["session-steps"].exists)
        XCTAssertFalse(app.buttons["session-start"].exists)
        attach(app, "Treino planejado — sem prescrição por segurança (645:749)")
        app.buttons["session-held-declare"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["flow-readiness"].waitForExistence(timeout: 5), "the declaration opens, nothing pre-answered")
    }

    /// #102 (Figma 30 `598:2705`): the Plano under a hold shows no week, only "Treino pausado por segurança" and the way back per sport.
    @MainActor
    func testPlanUnderAHoldShowsThePausedStateAndTheWayBack() {
        let app = launch("blocked")
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-paused"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["plan-summary"].exists, "no week, no dose")
        XCTAssertFalse(app.buttons["plan-session-w1-run-d1"].exists)
        XCTAssertTrue(anyLabel(app, containing: "Treino pausado por segurança"))
        attach(app, "Plano — treino pausado por segurança (598:2705)")
        app.buttons["plan-paused-declare-RUN"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["flow-readiness"].waitForExistence(timeout: 5))
    }

    /// QRE #131 P2-5 (orchestrator's decision): under a hold every Plano segment is the paused state; no plan volume anywhere.
    @MainActor
    func testUnderAHoldEverySegmentIsPaused() {
        let app = launch("blocked")
        app.buttons["tab-plan"].tap()
        for seg in ["month", "phases", "week"] {
            let b = app.buttons["plan-segment-\(seg)"]
            XCTAssertTrue(b.waitForExistence(timeout: 10))
            b.tap()
            XCTAssertTrue(app.descendants(matching: .any)["plan-paused"].waitForExistence(timeout: 5), seg)
            for volume in ["plan-month", "plan-phases", "plan-summary"] {
                XCTAssertFalse(app.descendants(matching: .any)[volume].exists, "\(volume) under a hold, segment \(seg)")
            }
        }
        attach(app, "Plano — retenção em todos os segmentos")
    }

    /// QRE #131 P3-4 (Figma 31 `645:1407`): a provisional session shows its notice and cannot be started.
    @MainActor
    func testAProvisionalSessionCannotStart() {
        let app = launch("needs-input")
        app.buttons["tab-plan"].tap()
        let row = app.buttons["plan-session-w0-run-d6"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        scrollToReach(app, row)
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["session-provisional"].waitForExistence(timeout: 5))
        let start = app.buttons["session-start"]
        XCTAssertTrue(start.exists)
        XCTAssertFalse(start.isEnabled, "a projection is never startable")
    }

    /// #102 (Figma 30 `592:109`, 31 `645:807`): the athlete's own "não feito" row reads "Não feita · conta zero…", and its detail says so.
    @MainActor
    func testANotDoneSessionReadsAsNotDoneInThePlanAndItsDetail() {
        let app = launch("week-done")
        app.buttons["tab-plan"].tap()
        let row = app.buttons["plan-session-w0-run-d3"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("Não feita · conta zero e não é reposta"), row.label)
        attach(app, "Plano — semana com treino não feito (592:109)")
        scrollToReach(app, row)
        row.tap()
        XCTAssertTrue(app.descendants(matching: .any)["session-missed"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["session-start"].exists, "a session the athlete reported not done is not started from here")
        attach(app, "Treino planejado — não feito (645:807)")
    }

    /// #102 (Figma 30 `592:480`, `592:820`): the next week is provisional and "Voltar para esta semana" returns; a past week is closed.
    @MainActor
    func testWeekNavigationShowsProvisionalAndReturns() {
        let app = launch("returning")
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-summary"].waitForExistence(timeout: 10))
        app.buttons["Próxima semana"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-week-ahead"].waitForExistence(timeout: 5))
        XCTAssertTrue(anyLabel(app, containing: "Ela se confirma na virada"))
        attach(app, "Plano — próxima semana, provisória (592:480)")
        app.buttons["plan-week-back"].tap()
        XCTAssertFalse(app.descendants(matching: .any)["plan-week-ahead"].waitForExistence(timeout: 2))
        app.buttons["Semana anterior"].tap()
        let past = app.descendants(matching: .any)["plan-week-past"]
        scrollToReach(app, past)
        XCTAssertTrue(past.exists)
        attach(app, "Plano — semana passada, fechada (592:820)")
    }

    /// #102 (Figma 30 `596:1403`, `596:1812`): the month is navigated month by month and "Voltar para novembro" returns.
    @MainActor
    func testMonthNavigatesAndReturns() {
        let app = launch("today")
        app.buttons["tab-plan"].tap()
        app.buttons["plan-segment-month"].tap()
        let title = app.descendants(matching: .any)["plan-month-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertTrue(title.label.hasPrefix("Novembro"), title.label)
        attach(app, "Plano — mês, novembro (596:1403)")
        app.buttons["Próximo mês"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-month-title"].label.hasPrefix("Dezembro"))
        attach(app, "Plano — mês, dezembro (596:1812)")
        app.buttons["plan-month-back"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan-month-title"].label.hasPrefix("Novembro"))
    }

    /// #102 visual review (P1, accessibility-large and XXXL): the segments stay whole and on screen, side by side without overlapping; the
    /// week's rows and the ring stay inside the screen. Plano has no large-text frame: the layout reflows (segments under the title, the
    /// reading under the ring) instead of clipping.
    @MainActor
    func testPlanAtTheLargestTextSizeDoesNotClip() {
        let app = launch("today", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        app.buttons["tab-plan"].tap()
        let screen = app.windows.firstMatch.frame
        let segments = ["week", "month", "phases"].map { app.buttons["plan-segment-\($0)"] }
        XCTAssertTrue(segments[0].waitForExistence(timeout: 10))
        for (i, seg) in segments.enumerated() {
            XCTAssertTrue(screen.contains(seg.frame), "segment \(i) is fully on screen: \(seg.frame)")
            if i > 0 { XCTAssertLessThanOrEqual(segments[i - 1].frame.maxX, seg.frame.minX + 1, "segments do not overlap") }
        }
        let summary = app.descendants(matching: .any)["plan-summary"]
        XCTAssertTrue(summary.exists)
        XCTAssertLessThanOrEqual(summary.frame.maxX, screen.maxX + 1)
        attach(app, "Plano — texto acessível XXXL (topo)")
        let row = app.buttons["plan-session-w0-run-d1"]
        scrollToReach(app, row)
        XCTAssertTrue(row.exists)
        XCTAssertLessThanOrEqual(row.frame.maxX, screen.maxX + 1, "the row's text stays on screen")
        attach(app, "Plano — texto acessível XXXL (dia a dia)")
    }

    /// #131 visual review P1 (Figma 31 `645:1407`, `645:807`): at AccessibilityXXXL the metric grid is one column and every prescribed value
    /// stays whole on screen (never truncated nor scaled away).
    @MainActor
    func testSessionMetricsAtTheLargestTextSizeAreOneColumnAndOnScreen() {
        for (scenario, id) in [("needs-input", "w0-run-d6"), ("week-done", "w0-run-d3")] {
            let app = launch(scenario, extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
                                               "-route", "session/\(id)"])
            XCTAssertTrue(app.descendants(matching: .any)["screen-session"].waitForExistence(timeout: 10))
            let screen = app.windows.firstMatch.frame
            let metrics = (0..<6).map { app.descendants(matching: .any)["session-metric-\($0)"] }.filter { $0.exists }
            XCTAssertGreaterThanOrEqual(metrics.count, 2, scenario)
            for m in metrics {
                XCTAssertEqual(m.frame.minX, metrics[0].frame.minX, accuracy: 1, "one column (\(scenario))")
                XCTAssertLessThanOrEqual(m.frame.maxX, screen.maxX + 1, "\(m.label) stays on screen (\(scenario))")
            }
            attach(app, "Treino planejado — métricas em AccessibilityXXXL (\(scenario))")
            app.terminate()
        }
    }
}
