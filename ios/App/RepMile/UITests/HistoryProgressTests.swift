import XCTest

/// Histórico (50) and Progresso (60) on the dedicated simulator.
final class HistoryProgressTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    @MainActor
    func testHistoryKeepsMeasuredDeclaredAndContestedApart() {
        let app = launch("history-unplanned")
        app.buttons["tab-history"].tap()
        XCTAssertTrue(el(app, "screen-history").waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'medidos'")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'você corrigiu para'")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Não foi salvo como sessão separada'")).firstMatch.exists)
        XCTAssertTrue(el(app, "health-status").exists)
        attach(app, "Histórico — avulsas, medida × corrigida, mescla")
    }

    @MainActor
    func testConflictedRowShowsEveryVoice() {
        let app = launch("history-conflict")
        app.buttons["tab-history"].tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'history-row-'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(el(app, "history-voice-ATHLETE").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "history-voice-DEVICE").exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH 'Parou'")).firstMatch.exists, "the athlete's stop is visible in its voice")
        attach(app, "Histórico — vozes do atleta e do relógio")
    }

    /// #186 (Histórico `687:2298`): a partial log of a due session (the real engine's record, `Captures/i186-partial-*`: today's strength with
    /// two sets stated and 30 min, yesterday's run "Fiz só uma parte" with 25 min) is never "Não feito" in the athlete's voice. The row and the
    /// voice say only what was declared; the Figma's "Parcial" waits for the engine's partial field (FD-3, #135).
    @MainActor
    func testAPartialLogSaysOnlyWhatTheAthleteDeclared() {
        let app = launch("history-partial")
        app.buttons["tab-history"].tap()
        let strength = app.buttons["history-row-ob_cc16ce1b30beac486c48e56559"], run = app.buttons["history-row-ob_4351c6f773fa183ee0efeb0bd8"]
        XCTAssertTrue(strength.waitForExistence(timeout: 10))
        XCTAssertTrue(strength.label.contains("30 min · 2 séries"), strength.label)
        XCTAssertFalse(strength.label.contains("Não feito"), strength.label)
        XCTAssertTrue(run.exists)
        XCTAssertTrue(run.label.contains("25:00"), run.label)
        XCTAssertFalse(run.label.contains("Não feito"), run.label)
        attach(app, "#186 Histórico — registros parciais")
        strength.tap()
        let voice = el(app, "history-voice-ATHLETE")
        XCTAssertTrue(voice.waitForExistence(timeout: 5))
        XCTAssertTrue(voice.label.contains("30 min"), voice.label)
        XCTAssertFalse(voice.label.contains("Não feito"), voice.label)
        XCTAssertFalse(voice.label.contains("Feito"), "a partial log is never said to be done: \(voice.label)")
        attach(app, "#186 Histórico — detalhe: Você · 30 min")
    }

    /// Scrolls until `e` lies whole in the band the athlete sees: below the sheet's navigation bar and above the keyboard. "Hittable" alone
    /// is not enough: a swipe can leave a row under the inline bar, which then takes the tap (the answer is never given).
    @MainActor
    private func reveal(_ app: XCUIApplication, _ e: XCUIElement) {
        func band() -> (top: CGFloat, bottom: CGFloat) {
            let bar = app.navigationBars.firstMatch, keys = app.keyboards.firstMatch
            return (bar.exists ? bar.frame.maxY : app.frame.minY, keys.exists ? keys.frame.minY : app.frame.maxY)
        }
        var tries = 0
        while tries < 10 {
            let (top, bottom) = band()
            if e.isHittable && e.frame.minY >= top && e.frame.maxY <= bottom { break }
            if e.exists && e.frame.minY < top { app.swipeDown(velocity: .slow) } else { app.swipeUp(velocity: .slow) }
            tries += 1
        }
    }
    @MainActor private func tapVisible(_ app: XCUIApplication, _ e: XCUIElement) { reveal(app, e); e.tap() }

    /// #58, #59: a kept correction says "salvo" and the history is read again. The correction asks the eligibility screen with it (the engine
    /// records no report without one): "Enviar correção" stays off until the six flags are answered "não" and confirmed. The fixture reader is
    /// static per scenario, so the re-read returns the same capture (the uncontested row): that the re-read row carries the correction and is
    /// offered again (#70) is covered by unit tests and by `testACorrectedRowIsOfferedAgain`.
    @MainActor
    func testKeptCorrectionIsSaved() {
        let app = launch("today")
        app.buttons["tab-history"].tap()
        let row = app.buttons["history-row-ob_0e0b22854e702dd5da6c7bca67"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let contest = app.buttons["history-contest"]
        XCTAssertTrue(contest.waitForExistence(timeout: 5))
        contest.tap()
        let km = app.textFields["contest-km"]
        XCTAssertTrue(km.waitForExistence(timeout: 5))
        km.tap(); km.typeText("7")
        let send = app.buttons["contest-send"]
        XCTAssertFalse(send.isEnabled, "no screen answered: nil is not \"não\"")
        for k in ["pain", "persistentPain", "injury", "illness", "functionalLimitation", "clinicalConcern"] {
            let no = app.buttons["eligibility-\(k)-no"]
            tapVisible(app, no)
            XCTAssertTrue(no.isSelected, "\(k) answered \"não\"")
        }
        XCTAssertFalse(send.isEnabled, "all \"não\" but not confirmed")
        let confirm = app.switches["eligibility-confirm"]
        reveal(app, confirm)
        confirm.switches.firstMatch.tap()   // the switch itself, not the label beside it
        XCTAssertEqual(confirm.value as? String, "1", "the athlete confirmed none applies")
        XCTAssertTrue(send.isEnabled, "answered and confirmed")
        tapVisible(app, send)
        XCTAssertTrue(app.staticTexts["Salvo no seu histórico."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["history-contest"].exists, "not offered again on this screen")
        attach(app, "Histórico — correção salva")
    }

    /// #70 (a): a row already corrected is offered the correction again (the engine admits a correction of the correction in force, replay
    /// i70 §1), with the copy that says what the engine reads (SSCTR #59 P2-4): the measured value kept, the smaller of the two counted.
    @MainActor
    func testACorrectedRowIsOfferedAgain() {
        let app = launch("history-unplanned")
        app.buttons["tab-history"].tap()
        let row = app.buttons["history-row-ob_0e0b22854e702dd5da6c7bca67"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        XCTAssertTrue(el(app, "history-detail").waitForExistence(timeout: 5))
        let contest = app.buttons["history-contest"]
        XCTAssertTrue(contest.waitForExistence(timeout: 5), "a corrected row is offered again")
        contest.tap()
        XCTAssertTrue(app.textFields["contest-km"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["contest-km"].value as? String, "Distância (km)", "nothing pre-filled from the earlier correction")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'conta pela menor das duas'")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'como sua'")).firstMatch.exists, "the old promise is gone")
        attach(app, "Histórico — correção de uma linha já corrigida")
    }

    /// #70 (b): a lone "sim" is sent at once (the engine routes it before the other flags, replay i70 §3): "Enviar correção" turns on with
    /// the five others unanswered, and the answer is the clinical route, never "salvo" nor "envie de novo".
    @MainActor
    func testALoneSimIsSentAndRoutesToAHuman() {
        let app = launch("today")
        app.buttons["tab-history"].tap()
        let row = app.buttons["history-row-ob_0e0b22854e702dd5da6c7bca67"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let contest = app.buttons["history-contest"]
        XCTAssertTrue(contest.waitForExistence(timeout: 5))
        contest.tap()
        let km = app.textFields["contest-km"]
        XCTAssertTrue(km.waitForExistence(timeout: 5))
        km.tap(); km.typeText("7")
        let send = app.buttons["contest-send"]
        XCTAssertFalse(send.isEnabled, "no screen answered")
        let yes = app.buttons["eligibility-pain-yes"]
        tapVisible(app, yes)
        XCTAssertTrue(yes.isSelected)
        XCTAssertFalse(app.buttons["eligibility-illness-no"].isSelected, "the others stay unanswered")
        XCTAssertTrue(send.isEnabled, "a \"sim\" waits for no other flag")
        tapVisible(app, send)
        XCTAssertTrue(el(app, "contest-blocked").waitForExistence(timeout: 5), "the clinical route")
        XCTAssertFalse(app.staticTexts["Salvo no seu histórico."].exists)
        attach(app, "Histórico — um \"sim\" sozinho vai para a rota clínica")
    }

    @MainActor
    func testEmptyHistory() {
        let app = launch("first-week")
        app.buttons["tab-history"].tap()
        XCTAssertTrue(el(app, "screen-history").waitForExistence(timeout: 10))
    }

    /// #163 (`728:68`): Geral shows the plan so far, constancy and planned × done; the plan-scenario forecast is in no Progresso frame and is
    /// gone. Corrida keeps the estimates by distance (range first; an unavailable one says why); Força the main loads.
    @MainActor
    func testProgressTabsAndNoPlanScenario() {
        let app = launch("week-done")
        app.buttons["tab-progress"].tap()
        XCTAssertTrue(el(app, "progress-summary").waitForExistence(timeout: 10))
        XCTAssertTrue(el(app, "progress-consistency").exists)
        XCTAssertTrue(el(app, "progress-period").exists)
        XCTAssertFalse(el(app, "progress-forecast").exists, "'Se você seguir o plano' is not in the Progresso frames")
        XCTAssertFalse(app.staticTexts["Se você seguir o plano"].exists)
        attach(app, "Progresso — Geral")
        var tries = 0
        while !el(app, "progress-volume").exists && tries < 4 { app.swipeUp(); tries += 1 }
        XCTAssertTrue(el(app, "progress-volume").exists)
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        app.buttons["progress-tab-run"].tap()
        XCTAssertTrue(el(app, "progress-estimates").waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Precisa de um resultado de meia maratona ou mais longo."].exists, "an unavailable estimate shows its reason, never a number")
        XCTAssertFalse(el(app, "progress-summary").exists)
        attach(app, "Progresso — Corrida")
        app.buttons["progress-tab-strength"].tap()
        XCTAssertTrue(el(app, "progress-loads").waitForExistence(timeout: 5))
        attach(app, "Progresso — Força")
    }

    /// #163 (`687:2298`): one section per plan week with the record's counts, rows grouped by day, the chips and the search narrow the
    /// list, and the jump menu is offered.
    @MainActor
    func testHistorySearchFiltersAndDayGroups() {
        let app = launch("week-done")
        app.buttons["tab-history"].tap()
        let section = el(app, "history-section-week-0")
        XCTAssertTrue(section.waitForExistence(timeout: 10))
        XCTAssertTrue(section.label.contains("5 de 6 previstas até hoje"), section.label)
        XCTAssertTrue(el(app, "history-jump").exists)
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'history-row-'"))
        XCTAssertEqual(rows.count, 6)
        app.buttons["history-filter-strength"].tap()
        XCTAssertEqual(rows.count, 2, "Força: the two strength reports")
        XCTAssertTrue(app.buttons["history-filter-strength"].isSelected)
        app.buttons["history-filter-all"].tap()
        let search = app.textFields["history-search"]
        search.tap(); search.typeText("goblet")
        XCTAssertEqual(rows.count, 1, "an exercise logged in the report is found")
        attach(app, "Histórico — busca por exercício")
    }

    /// #163 evidence: named captures (the Figma node in the name) of Histórico and Progresso, exported per appearance by
    /// `audits/v1-ios-swiftui-2026-11-26/results/i163-histprog/captures.sh`. Reached by identifiers only.
    @MainActor
    func testCapturesHistoryAndProgress() {
        let mode = XCUIDevice.shared.appearance == .dark ? "escuro" : "claro"
        func shot(_ app: XCUIApplication, _ name: String) {
            Thread.sleep(forTimeInterval: 1.0)
            let a = XCTAttachment(screenshot: app.screenshot()); a.name = "i163 \(name) · pt-BR-\(mode)"; a.lifetime = .keepAlways; add(a)
        }
        let app = launch("week-done")
        app.buttons["tab-history"].tap()
        XCTAssertTrue(el(app, "history-section-week-0").waitForExistence(timeout: 10))
        shot(app, "50 687-2298 Historico (topo)")
        app.swipeUp(); shot(app, "50 687-2298 Historico (dias)")
        app.buttons["tab-progress"].tap()
        XCTAssertTrue(el(app, "progress-summary").waitForExistence(timeout: 10))
        shot(app, "60 728-68 Progresso Geral (topo)")
        app.swipeUp(); shot(app, "60 728-68 Progresso Geral (planejado e feito)")
        app.swipeUp(); shot(app, "60 728-68 Progresso Geral (capacidade e cargas)")
        app.swipeDown(); app.swipeDown(); app.swipeDown()
        app.buttons["progress-tab-run"].tap()
        XCTAssertTrue(el(app, "progress-estimates").waitForExistence(timeout: 5))
        shot(app, "60 729-478 Progresso Corrida (parcial)")
        app.buttons["progress-tab-strength"].tap()
        XCTAssertTrue(el(app, "progress-loads").waitForExistence(timeout: 5))
        shot(app, "60 730-748 Progresso Forca (parcial)")
    }
}
