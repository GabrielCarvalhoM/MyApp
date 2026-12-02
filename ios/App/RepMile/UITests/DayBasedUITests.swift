import XCTest

/// #147 B (Day-Based Training) and #174 A on the dedicated simulator (fixture composition; the Hoje/Plano scenarios replay the real engine's
/// answers for Lucas on his double day, `Captures/double-day-*`). Screenshots named "i147 …" / "i174 …" are the evidence captures.
final class DayBasedUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ args: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"] + args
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
    /// No shift, no order, no interval: the words the Figma removed (#147 B) and the sheet/buttons that imposed an order.
    @MainActor private func assertDayBased(_ app: XCUIApplication, _ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        for w in ["manhã", "noite", "tarde", "Próxima ·", "1º", "2º", "Por que nessa ordem", "Ordem do dia", "de intervalo", "Mudar dias ou horários",
                  "primeiro, corrida depois", "turno"] {
            XCTAssertFalse(anyLabel(app, containing: w), "\(screen) names \(w)", file: file, line: line)
        }
    }

    /// 09 (`862:2271`): days only. No shift chip, no substitute question; Continuar opens with the days; the reading says the day, and the
    /// lanes are only a representation. 16 (`836:882`) says the same.
    @MainActor
    func testTheWeekAsksDaysOnly() {
        let app = launch(["-scenario", "no-data", "-onboardingSeed", "lucas", "-onboardingStep", "week", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Em quais dias você treina?"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'ob-turn-'")).count, 0, "no shift chip")
        for w in ["Manhã", "Tarde", "Noite"] { XCTAssertFalse(app.buttons[w].exists, "\(w) chip") }
        XCTAssertFalse(el(app, "ob-week-adjust").exists, "no \"Ajustar um dia\"")
        XCTAssertEqual(el(app, "ob-week-shared").label, "Quinta tem corrida e força. A ordem e a hora ficam com você.")
        XCTAssertTrue(el(app, "ob-week-representation").exists)
        XCTAssertEqual(el(app, "ob-week-representation").label, "Corrida em cima e força embaixo é só a forma de mostrar.")
        XCTAssertTrue(app.buttons["ob-next"].isEnabled, "the days answer 09")
        assertDayBased(app, "09")
        attach(app, "i147 862-2271 09 sua semana")
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.staticTexts["Qual é o dia da corrida mais longa?"].waitForExistence(timeout: 10), "10 follows, no question in between")
        app.terminate()

        let respiro = launch(["-scenario", "no-data", "-onboardingSeed", "lucas", "-onboardingStep", "routineDone", "-onboardingPhase", "form"])
        let body = respiro.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Quinta com os dois; a hora e a ordem são suas.")).firstMatch
        XCTAssertTrue(body.waitForExistence(timeout: 15), "16 says the day, not a shift")
        XCTAssertFalse(anyLabel(respiro, containing: "turnos diferentes"))
        assertDayBased(respiro, "16")
        attach(respiro, "i147 836-882 16 sua semana")
    }

    /// 32 (`837:1323`, sheet `1791:10754`): one working way on, the legal line, no account control; it leads on to 33.
    @MainActor
    func testScreen32HasOnlyContinueOnThisIPhone() {
        let app = launch(["-scenario", "no-data", "-onboardingSeed", "lucas", "-onboardingStep", "dataUse", "-onboardingPhase", "account",
                          "-afterOnboarding", "lucas-onboarded"])
        let sheet = el(app, "ob-account")
        XCTAssertTrue(app.buttons["ob-continue-here"].waitForExistence(timeout: 15))
        XCTAssertEqual(sheet.buttons.count, 1, "one control in the sheet: \(sheet.buttons.allElementsBoundByIndex.map(\.label))")
        XCTAssertEqual(app.buttons["ob-continue-here"].label, "Continuar neste iPhone")
        XCTAssertTrue(app.buttons["ob-continue-here"].isEnabled)
        XCTAssertTrue(sheet.staticTexts["Seu plano fica neste iPhone"].exists)
        XCTAssertTrue(sheet.staticTexts["Ao continuar, você aceita os Termos de uso e a Política de privacidade."].exists)
        for dead in ["Já tenho conta", "Em breve", "Continuar com a Apple", "Continuar com o Google", "Continuar com e-mail", "indisponível"] {
            XCTAssertFalse(anyLabel(app, containing: dead), "dead control: \(dead)")
        }
        attach(app, "i174 837-1323 32 seu plano fica neste iPhone")
        app.buttons["ob-continue-here"].tap()
        XCTAssertTrue(app.buttons["ob-test-continue"].waitForExistence(timeout: 10), "33 follows")
    }

    /// Hoje (`572:203`) and Plano (`509:115`) on the double day: both sessions are "Hoje", no shift, no order; the session detail
    /// (`643:45`) has no order sheet.
    @MainActor
    func testTheDoubleDayOnHojePlanoAndTheSession() {
        var app = launch(["-scenario", "double-day"])
        let strength = app.buttons["today-card-w0-str-d3"], run = app.buttons["today-card-w0-run-d3"]
        XCTAssertTrue(strength.waitForExistence(timeout: 15))
        XCTAssertTrue(run.exists)
        XCTAssertTrue(anyLabel(app, containing: "Hoje · dia duplo"))
        for card in [strength, run] {
            XCTAssertTrue(card.label.contains("Hoje"), card.label)
            XCTAssertFalse(card.label.contains("Próxima") || card.label.contains("Previsto"), card.label)   // "Próxima" with or without "·"
        }
        assertDayBased(app, "Hoje")
        attach(app, "i147 572-203 hoje dia duplo")
        // The highlight and the start follow the athlete's pick (QRE #188 P2-1; #192 A, Founder comment 7333135338): the card on top by default, the
        // other one once tapped; nothing starts from the tap and no text speaks of an order.
        let start = app.buttons["today-start"]
        XCTAssertEqual(start.label, "Começar corrida leve")
        strength.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier == 'today-start' AND label == 'Começar corpo inteiro'")).firstMatch
            .waitForExistence(timeout: 5), start.label)
        XCTAssertFalse(el(app, "screen-session").exists, "the tap picks, it opens nothing")
        XCTAssertTrue(strength.label.contains("Hoje") && run.label.contains("Hoje"), "both stay Hoje")
        assertDayBased(app, "Hoje, força escolhida")
        attach(app, "i147 572-203 hoje dia duplo forca escolhida")
        let view = app.buttons["today-view-session"]
        XCTAssertTrue(scrollClearOfTabBar(app, view))
        view.tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        XCTAssertTrue(anyLabel(app, containing: "Corpo inteiro"), "Ver o treino follows the pick")
        app.terminate()
        app = launch(["-scenario", "double-day"])
        XCTAssertTrue(app.buttons["tab-plan"].waitForExistence(timeout: 15))
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "plan-summary").waitForExistence(timeout: 10))
        let row = app.buttons["plan-session-w0-run-d3"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["plan-session-w0-str-d3"].exists)
        XCTAssertTrue(scrollClearOfTabBar(app, row))
        for r in [row, app.buttons["plan-session-w0-str-d3"]] { XCTAssertFalse(r.label.contains("Próxima"), "no session of the double day is next: \(r.label)") }
        assertDayBased(app, "Plano")
        attach(app, "i147 509-115 plano dia duplo")
        row.tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        assertDayBased(app, "Treino planejado")
        attach(app, "i147 643-45 treino planejado dia duplo")
    }

    /// #192 A (Founder, comment 7333135338): the pick alternates, the start names the exact session, the highlighted card still opens its
    /// detail, VoiceOver says which one is selected, the hint shows until the first pick, and a tap never starts anything.
    @MainActor
    func testThePickAlternatesAndKeepsTheDetailAndVoiceOver() {
        let app = launch(["-scenario", "double-day"])
        let strength = app.buttons["today-card-w0-str-d3"], run = app.buttons["today-card-w0-run-d3"], start = app.buttons["today-start"]
        XCTAssertTrue(strength.waitForExistence(timeout: 15))
        let hint = el(app, "today-pick-hint")
        XCTAssertTrue(hint.exists, "the discreet hint before the first pick")
        XCTAssertEqual(hint.label, "Toque no outro treino para começar por ele.")
        XCTAssertTrue(run.isSelected, "VoiceOver: the card on top is the selected one by default")
        XCTAssertFalse(strength.isSelected)
        func waitStart(_ label: String) -> Bool {
            app.buttons.matching(NSPredicate(format: "identifier == 'today-start' AND label == %@", label)).firstMatch.waitForExistence(timeout: 5)
        }
        strength.tap()
        XCTAssertTrue(waitStart("Começar corpo inteiro"), start.label)
        XCTAssertTrue(strength.isSelected); XCTAssertFalse(run.isSelected)
        XCTAssertFalse(hint.exists, "the hint goes with the first pick")
        XCTAssertFalse(el(app, "screen-run").exists || el(app, "screen-session").exists, "no accidental start or navigation")
        run.tap()
        XCTAssertTrue(waitStart("Começar corrida leve"), start.label)
        XCTAssertTrue(run.isSelected)
        for w in ["primeiro", "próxim", "recomend", "manhã", "noite"] { XCTAssertFalse(anyLabel(app, containing: w), "the pick says \(w)") }
        run.tap()   // the selected card opens its own detail: no navigation is lost
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        XCTAssertTrue(anyLabel(app, containing: "Corrida leve"))
        attach(app, "i147 643-45 detalhe pelo cartao escolhido")
    }

    /// Large text (Figma 83): the pick and the exact start hold at an accessibility size.
    @MainActor
    func testThePickAtLargeText() {
        let app = launch(["-scenario", "double-day", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        let strength = app.buttons["today-card-w0-str-d3"]
        XCTAssertTrue(strength.waitForExistence(timeout: 15))
        strength.tap()
        let start = app.buttons.matching(NSPredicate(format: "identifier == 'today-start' AND label == 'Começar corpo inteiro'")).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertTrue(scrollClearOfTabBar(app, start))
        attach(app, "i192 572-203 texto grande forca escolhida")
    }

    /// No pick where there is nothing to choose: one session today, a double day with one done, a hold. The card opens its detail.
    @MainActor
    func testNoPickWithOneSessionOneLeftOrAHold() {
        var app = launch(["-scenario", "today"])
        XCTAssertTrue(app.buttons["today-start"].waitForExistence(timeout: 15))
        XCTAssertFalse(el(app, "today-pick-hint").exists, "one session today")
        app.terminate()
        app = launch(["-scenario", "double-day-strength-done"])
        let run = app.buttons["today-card-w0-run-d3"]
        XCTAssertTrue(run.waitForExistence(timeout: 15))
        XCTAssertFalse(el(app, "today-pick-hint").exists, "one session left")
        XCTAssertFalse(run.isSelected, "nothing to choose: no selected state announced")
        app.buttons["today-card-w0-str-d3"].tap()
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10), "the done card opens its detail")
        app.terminate()
        app = launch(["-scenario", "blocked"])
        XCTAssertTrue(el(app, "hold-how-back").waitForExistence(timeout: 15))
        XCTAssertFalse(el(app, "today-pick-hint").exists, "a hold: no pick")
        XCTAssertFalse(app.buttons["today-start"].exists, "a hold: no start")
    }

    /// `508:69`: the strength done at 07:00 reads done; the run still reads "Hoje" and is the one to start.
    @MainActor
    func testTheDoubleDayAfterTheStrength() {
        let app = launch(["-scenario", "double-day-strength-done"])
        let strength = app.buttons["today-card-w0-str-d3"], run = app.buttons["today-card-w0-run-d3"]
        XCTAssertTrue(strength.waitForExistence(timeout: 15))
        XCTAssertTrue(strength.label.contains("Feito"), strength.label)
        XCTAssertTrue(run.label.contains("Hoje"), run.label)
        XCTAssertEqual(app.buttons["today-start"].label, "Começar corrida leve", "the one left")
        // Visual #188 P2-A (`508:69`): what was done, then what is left; the body speaks of what is left only.
        XCTAssertEqual(el(app, "today-headline").label, "Força feita. Falta a corrida leve.")
        XCTAssertFalse(anyLabel(app, containing: "Corpo inteiro: 5 exercícios"), "the body is about the run left")
        XCTAssertTrue(anyLabel(app, containing: "Corrida leve: 40 min"))
        assertDayBased(app, "Hoje, força feita")
        attach(app, "i147 508-69 hoje forca feita")
    }

    /// QRE #188 P2-1: the double day under a host gate that starts nothing (clinical human required): no pick, no hint, no selected state,
    /// no start.
    @MainActor
    func testTheDoubleDayHeldOffersNoPickAndNoStart() {
        let app = launch(["-scenario", "double-day-held"])
        let strength = app.buttons["today-card-w0-str-d3"], run = app.buttons["today-card-w0-run-d3"]
        XCTAssertTrue(strength.waitForExistence(timeout: 15))
        XCTAssertFalse(el(app, "today-pick-hint").exists)
        XCTAssertFalse(strength.isSelected || run.isSelected, "nothing selected under a hold")
        XCTAssertFalse(app.buttons["today-start"].exists, "nothing starts under a hold")
        assertDayBased(app, "Hoje, dia duplo retido")
        attach(app, "i192 572-203 dia duplo retido")
        // QRE #188 r2 P3: a held card opens its session's read-only detail (the hold's card there, nothing to start), as on Plano; it picks
        // nothing and starts nothing.
        strength.tap()
        let opened = el(app, "screen-session").waitForExistence(timeout: 10)
        attach(app, "toque no cartao retido")
        XCTAssertTrue(opened, "the held card opens its detail")
        XCTAssertFalse(el(app, "screen-run").exists)
    }

    /// QRE #188 P2-1, #192 condition 3: the strength cannot start (host: not executable). No hint invites to start it; the pick never gets
    /// around the gate: picking it turns the start into "Começar corpo inteiro", disabled, with the host's reason.
    @MainActor
    func testTheDoubleDayWithTheStrengthUnavailable() {
        let app = launch(["-scenario", "double-day-unavailable"])
        let strength = app.buttons["today-card-w0-str-d3"]
        XCTAssertTrue(strength.waitForExistence(timeout: 15))
        XCTAssertFalse(el(app, "today-pick-hint").exists, "no hint to start what cannot start")
        let start = app.buttons["today-start"]
        XCTAssertEqual(start.label, "Começar corrida leve")
        XCTAssertTrue(start.isEnabled)
        strength.tap()
        let blocked = app.buttons.matching(NSPredicate(format: "identifier == 'today-start' AND label == 'Começar corpo inteiro'")).firstMatch
        XCTAssertTrue(blocked.waitForExistence(timeout: 5), start.label)
        XCTAssertFalse(blocked.isEnabled, "the pick never gets around the host's gate")
        XCTAssertEqual(el(app, "today-start-reason").label, "Este treino não está liberado no plano.")
        XCTAssertFalse(el(app, "screen-run").exists)
        attach(app, "i192 572-203 forca indisponivel escolhida")
    }
}
