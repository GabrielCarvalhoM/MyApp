import XCTest

/// #72: "Não estou 100%" from the shell, the readiness declaration and "não posso neste dia" ask the eligibility screen themselves (the
/// engine reads it before anything else: without it a red-flag sign gets no clinical route). The signs come first; the screen is the only
/// gate on the send; a red flag alone with the screen reaches the safety pause (fixture mode answers as the engine).
final class EligibilityRestUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ scenario: String, _ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"] + extra
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor
    private func openNotFeeling(_ app: XCUIApplication, _ condition: String) {
        XCTAssertTrue(scrollClearOfTabBar(app, el(app, "today-changed")), "#99: above the tab bar area (880:4403)")
        el(app, "today-changed").tap()
        XCTAssertTrue(app.buttons["changes-not-feeling"].waitForExistence(timeout: 5))
        app.buttons["changes-not-feeling"].tap()
        XCTAssertTrue(el(app, "flow-not-feeling-100").waitForExistence(timeout: 5))
        app.buttons["condition-\(condition)"].tap()
        app.buttons["nf-continue"].tap()   // 843:1631: mark, then "Continuar"
    }

    @MainActor
    func testNotFeeling100AsksTheEngineSignsAndTheScreen() {
        let app = launch("today")
        openNotFeeling(app, "MINOR_DISCOMFORT")
        XCTAssertTrue(el(app, "signs-9").waitForExistence(timeout: 5), "MINOR_DISCOMFORT asks 9 signs")
        attach(app, "72 — 9 sinais (843:1751)")
        for sign in ["feverOrChills", "chestPainPressureOrTightness", "breathlessAtRest", "palpitationsAtRest", "faintingOrDizziness",
                     "painThatChangesMovement", "swelling", "injuryFromFallOrImpact", "gettingWorse"] {
            let b = app.buttons["sign-\(sign)-no"]
            scrollToReach(app, b); b.tap()
        }
        let send = app.buttons["nf-send"]
        XCTAssertFalse(send.isEnabled, "every sign answered, the screen not: nothing is sent")
        answerReportScreen(app)
        let intent = app.buttons["intent-REDUCE_LIGHT"]
        scrollToReach(app, intent); intent.tap()
        scrollToReach(app, send)
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(el(app, "nf-kept").waitForExistence(timeout: 5))
    }

    /// A red flag waits for nothing but the screen: no other sign, no intent.
    @MainActor
    func testARedFlagAloneWithTheScreenReachesTheSafetyPause() {
        let app = launch("today")
        openNotFeeling(app, "MILD_ILLNESS")
        let chest = app.buttons["sign-chestPainPressureOrTightness-yes"]
        XCTAssertTrue(chest.waitForExistence(timeout: 5))
        chest.tap()
        let send = app.buttons["nf-send"]
        XCTAssertFalse(send.isEnabled, "the engine routes no sign without the screen")
        answerReportScreen(app)
        scrollToReach(app, send)
        XCTAssertTrue(send.isEnabled, "the other signs and the intent are left unanswered")
        send.tap()
        XCTAssertTrue(el(app, "nf-blocked").waitForExistence(timeout: 5))
        attach(app, "72 — sinal de alerta + triagem: pausa por segurança (#72)")
    }

    @MainActor
    func testBlockedReadinessAsksFifteenSignsAndTheScreenAndReturns() {
        let app = launch("blocked")
        scrollClearOfTabBar(app, app.buttons["hold-declare"])   // #163 I14: "Como voltar" sits above it
        app.buttons["hold-declare"].tap()   // #99: "Declarar que estou pronto", the hold's neutral secondary
        XCTAssertTrue(el(app, "signs-15").waitForExistence(timeout: 5))
        app.buttons["readiness-recovered-yes"].tap()
        attach(app, "72 — prontidão, 15 sinais (843:1980)")
        let send = app.buttons["readiness-send"]
        XCTAssertFalse(send.isEnabled)
        // In on-screen order: the 15 signs (every one answered, none "sim"), then the screen.
        for sign in ["feverOrChills", "chestPainPressureOrTightness", "breathlessAtRest", "palpitationsAtRest", "faintingOrDizziness",
                     "painThatChangesMovement", "swelling", "injuryFromFallOrImpact", "gettingWorse", "bodyWideAches", "exhaustionAtRest",
                     "vomitingDiarrhoeaNauseaOrAbdominalPain", "moderateOrSevereCough", "severeHeadache", "severeNoseOrThroat"] {
            let b = app.buttons["sign-\(sign)-no"]
            scrollToReach(app, b); b.tap()
        }
        XCTAssertFalse(send.isEnabled, "without the screen the engine cannot release the hold")
        answerReportScreen(app)
        scrollToReach(app, send)
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(el(app, "readiness-returning").waitForExistence(timeout: 5))
    }

    /// #160: before week 1 the engine holds the declaration (HOLD, ok, nothing recorded; `Captures/nf-hold-before-week1*`). The athlete
    /// reads that the report was not saved (#175 A `1791:7728`), never "Falta uma resposta sua" and never the operational error; the same
    /// for a red flag, which the engine routes nowhere before week 1 (#161, engine), without the no-sign sentence.
    @MainActor
    func testBeforeWeek1TheEnginesHoldIsShownNotAnError() {
        // The path before the start is closed until #161 (`PreStartSafetyGate`, QRE #187 P1-2): without the gate Hoje has no entry.
        let closed = launch("first-week")
        XCTAssertTrue(el(closed, "today-headline").waitForExistence(timeout: 10))
        closed.swipeUp()
        XCTAssertFalse(el(closed, "today-changed").exists, "no \"Algo mudou antes de começar?\" while the gate is closed")
        closed.terminate()
        // Behind the gate (Debug `-preStartSafetyGate`): the condition of the captures (`nf-hold-before-week1*`, MINOR_DISCOMFORT), with and
        // without the red flag.
        for (condition, yes) in [("MINOR_DISCOMFORT", nil), ("MINOR_DISCOMFORT", "chestPainPressureOrTightness")] as [(String, String?)] {
            let app = launch("first-week", ["-preStartSafetyGate"])
            openNotFeeling(app, condition)
            XCTAssertTrue(app.buttons["sign-feverOrChills-no"].waitForExistence(timeout: 5))
            let ids = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sign-' AND identifier ENDSWITH '-no'")).allElementsBoundByIndex.map(\.identifier)
            for id in ids { let b = app.buttons[yes.map { id == "sign-\($0)-no" ? "sign-\($0)-yes" : id } ?? id]; scrollToReach(app, b); b.tap() }
            answerReportScreen(app)
            let send = app.buttons["nf-send"]
            scrollToReach(app, send)
            send.tap()
            XCTAssertTrue(el(app, "nf-held").waitForExistence(timeout: 5), "the engine's HOLD")
            // #175 A (`1791:7728`): the plan has not started and the report was not kept, with the plan's real first day; never "Falta uma
            // resposta sua" (`598:2601`), no retry (the HOLD before week 1 is deterministic, QRE #187 P2-1).
            XCTAssertFalse(app.staticTexts["Falta uma resposta sua"].exists)
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Seu plano ainda não começou, e este relato não foi guardado'")).firstMatch.exists)
            XCTAssertTrue(app.staticTexts["Seu plano começa segunda, 16 nov."].exists)
            XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Nenhuma das suas respostas é sinal de alerta'")).firstMatch.exists, yes == nil,
                           "the no-sign sentence only when every sign was answered não")
            XCTAssertFalse(app.buttons["nf-not-saved-retry"].exists)
            XCTAssertFalse(anyText(app, "sinal de alerta antes disso"), "no promise about alert signs before #161")
            XCTAssertFalse(app.staticTexts["Não deu certo agora"].exists, "an answer of the engine is never the operational error")
            XCTAssertFalse(el(app, "nf-kept").exists, "a HOLD is not \"plano mantido\"")
            attach(app, "160 nf-held 843-1631 antes da semana 1 · \(yes ?? "todos não")")
            app.terminate()
        }
    }

    /// QRE #187 P1-1: every sign "não" but a screen flag (injury) "sim" before the start: never "nenhuma das suas respostas é sinal de alerta".
    /// FIXTURE: front C's fixture answers a clinical flag with the clinical route (`actions-E2-break-clinical`), which the real engine does
    /// not give before week 1 (#161). Before the gate opens, this case is captured from the real engine and must be `nf-held` (QRE #187 P3-A).
    @MainActor
    func testBeforeWeek1AnInjuryFlagIsNeverNoSign() {
        let app = launch("first-week", ["-preStartSafetyGate"])
        openNotFeeling(app, "MINOR_DISCOMFORT")
        XCTAssertTrue(app.buttons["sign-feverOrChills-no"].waitForExistence(timeout: 5))
        let ids = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sign-' AND identifier ENDSWITH '-no'")).allElementsBoundByIndex.map(\.identifier)
        for id in ids { let b = app.buttons[id]; scrollToReach(app, b); b.tap() }
        answerReportScreen(app, yes: "injury")
        let send = app.buttons["nf-send"]
        scrollToReach(app, send)
        XCTAssertTrue(send.isEnabled)
        send.tap()
        XCTAssertTrue(el(app, "nf-blocked").waitForExistence(timeout: 5) || el(app, "nf-held").waitForExistence(timeout: 5), "an answer is shown")
        XCTAssertFalse(anyText(app, "Nenhuma das suas respostas é sinal de alerta"))
        XCTAssertFalse(anyText(app, "a primeira semana não muda"))
        attach(app, "175 1791-7728 antes da semana 1 · lesão sim · FIXTURE (rota clínica da fixture, não do motor)")
    }

    @MainActor
    private func anyText(_ app: XCUIApplication, _ s: String) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch.exists
    }

    @MainActor
    func testCantThisDayWithAYesShowsTheSafetyPauseAndNoProposal() {
        let app = launch("pending")
        app.buttons["tab-plan"].tap()
        let row = app.buttons["plan-session-w0-run-d3"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
        let cant = app.buttons["session-cant-this-day"]
        XCTAssertTrue(cant.waitForExistence(timeout: 10))
        cant.tap()
        answerReportScreen(app, yes: "injury")
        let send = app.buttons["move-send"]
        scrollToReach(app, send)
        send.tap()
        XCTAssertTrue(el(app, "move-blocked").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["move-accept"].exists, "a clinical route is never a proposal")
        attach(app, "Mover — triagem com \"sim\": pausa por segurança (#72)")
    }
}
