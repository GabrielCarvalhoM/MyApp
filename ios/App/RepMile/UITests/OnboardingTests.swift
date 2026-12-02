import XCTest

/// Onboarding (Figma 10 `551:5`, #101) on the dedicated simulator, from the NOT_ENROLLED state. The answers of a Figma persona are seeded
/// with the Debug-only `-onboardingSeed` (fixture composition); the journeys then tap through the real screens.
final class OnboardingUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "no-data", "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"] + extra
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["screen-onboarding"].waitForExistence(timeout: 15))
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor
    private func waitEnabled(_ e: XCUIElement, _ enabled: Bool = true, _ what: String) {
        let p = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isEnabled == %@", NSNumber(value: enabled)), object: e)
        XCTAssertEqual(XCTWaiter.wait(for: [p], timeout: 10), .completed, what)
    }

    /// 01 → 02 → 03 → 04: nothing is pre-answered; Continuar opens only with an answer; "Já tenho conta" is held (no account in V1, D18).
    @MainActor
    func testTheFirstQuestionsWaitForAnAnswer() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["Corrida e força na mesma semana"].exists)
        XCTAssertFalse(app.buttons["ob-have-account"].isEnabled, "no account exists yet")
        attach(app, "10 · 01 Abertura (835:2069)")
        app.buttons["ob-start"].tap()
        XCTAssertTrue(app.staticTexts["O que você quer treinar?"].waitForExistence(timeout: 10))
        waitEnabled(app.buttons["ob-next"], false, "02: no choice, no Continuar")
        el(app, "ob-train-both").tap()
        waitEnabled(app.buttons["ob-next"], true, "02 answered")
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.staticTexts["O que você busca na corrida?"].waitForExistence(timeout: 10))
        waitEnabled(app.buttons["ob-next"], false, "03: no choice")
        app.buttons["ob-pill-10K"].tap()
        waitEnabled(app.buttons["ob-next"], true, "03 answered")
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.staticTexts["Quando é a prova?"].waitForExistence(timeout: 10))
        waitEnabled(app.buttons["ob-next"], false, "04: the wheel starts at —, no date chosen")
        XCTAssertFalse(app.staticTexts["O que você tem para treinar força?"].exists, "the invented screen is gone")
    }

    /// Lucas (`837:1144`): from the unsent answers on this iPhone (`838:3918`) to Hoje, through 29 → 30 → 31 → 32 → 34.
    @MainActor
    func testLucasBuildsThePlanAndReachesToday() {
        let app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "dataUse"])
        XCTAssertTrue(app.buttons["ob-resume-continue"].waitForExistence(timeout: 10), "838:3918 Retomar")
        attach(app, "10 · Retomar o cadastro (838:3918)")
        app.buttons["ob-resume-continue"].tap()
        XCTAssertTrue(app.staticTexts["Como seus dados são usados"].waitForExistence(timeout: 10))
        app.buttons["ob-build"].tap()
        XCTAssertTrue(app.buttons["ob-save"].waitForExistence(timeout: 20), "31 Plano pronto")
        attach(app, "10 · 31 Plano pronto (837:1144)")
        app.buttons["ob-save"].tap()
        XCTAssertTrue(app.buttons["ob-continue-here"].waitForExistence(timeout: 10), "32 Seu plano fica neste iPhone")
        XCTAssertFalse(app.buttons["ob-account-apple"].exists, "#174 A: no account button (#28)")
        attach(app, "10 · 32 Seu plano fica neste iPhone (837:1323)")
        app.buttons["ob-continue-here"].tap()
        XCTAssertTrue(app.buttons["ob-test-continue"].waitForExistence(timeout: 10), "33 build de teste")
        attach(app, "10 · 33 Assinar · build de teste (1491:8865)")
        app.buttons["ob-test-continue"].tap()
        XCTAssertTrue(app.buttons["ob-go-today"].waitForExistence(timeout: 10), "34 Primeira semana")
        XCTAssertFalse(app.buttons["ob-change-days"].exists, "audit #163 I9: no inert link")
        attach(app, "163 34 837-1239 primeira semana sem link inerte")
        app.buttons["ob-go-today"].tap()
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 15))
        attach(app, "Hoje — depois do cadastro")
    }

    /// 27 → 27b: a marked sign is confirmed or reviewed; the real engine's answer (`Captures/onboard-clinical`) is "Retido por segurança".
    @MainActor
    func testAMarkedSignIsConfirmedThenHeld() {
        let app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "care", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Algum destes vale para você hoje?"].waitForExistence(timeout: 10))
        el(app, "ob-care-persistentPain").tap()
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.buttons["ob-care-confirm"].waitForExistence(timeout: 10), "27b")
        attach(app, "10 · 27b Confirmar a resposta (838:4148)")
        app.buttons["ob-care-review"].tap()
        XCTAssertTrue(app.buttons["ob-care-confirm"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Algum destes vale para você hoje?"].exists, "review stays on Cuidados")
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.buttons["ob-care-confirm"].waitForExistence(timeout: 10))
        app.buttons["ob-care-confirm"].tap()
        XCTAssertTrue(app.staticTexts["O plano parte do que você já faz"].waitForExistence(timeout: 10), "28 respiro")
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.buttons["ob-build"].waitForExistence(timeout: 10))
        app.buttons["ob-build"].tap()
        XCTAssertTrue(app.staticTexts["Por enquanto, sem treinos prescritos"].waitForExistence(timeout: 20), "838:3689")
        XCTAssertFalse(app.buttons["ob-held-declare"].isEnabled, "no record to declare on (D24)")
        XCTAssertFalse(app.buttons["tab-today"].exists)
        attach(app, "10 · Retido por segurança (838:3689)")
    }

    /// D21 A (#113): the × of a question goes straight to "Continue de onde parou" (`838:3918`) with no sheet; "Continuar de onde
    /// parei" comes back to the same question with its answer.
    @MainActor
    func testCloseGoesStraightToResume() {
        let app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "duration", "-onboardingPhase", "form"])
        XCTAssertTrue(app.buttons["ob-close"].waitForExistence(timeout: 10))
        attach(app, "10 · 12 com × (D21)")
        app.buttons["ob-close"].tap()
        XCTAssertTrue(app.buttons["ob-resume-continue"].waitForExistence(timeout: 10), "838:3918, no confirmation sheet")
        XCTAssertFalse(app.sheets.firstMatch.exists)
        attach(app, "10 · Retomar depois do × (838:3918)")
        app.buttons["ob-resume-continue"].tap()
        XCTAssertTrue(app.buttons["ob-close"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ob-next"].isEnabled, "the answer kept")
    }

    /// #120 item 5 B (`1652:2723`): a held send names its reason; "Revisar resposta" opens 27 and, once answered, Continuar is back on 29.
    @MainActor
    func testAHeldSendNamesItsReasonAndReviewsIt() {
        let app = launch(["-onboardingSeed", "pregnancy", "-onboardingStep", "dataUse", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Esta versão ainda não monta plano com gestação atual ou parto nos últimos 12 meses."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["ob-build"].isEnabled)
        app.buttons["ob-hold-review"].tap()
        XCTAssertTrue(app.staticTexts["Algum destes vale para você hoje?"].waitForExistence(timeout: 10), "27 opened directly")
        el(app, "ob-care-none").tap()
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.buttons["ob-build"].waitForExistence(timeout: 10), "back on 29, not through the rest")
        XCTAssertTrue(app.buttons["ob-build"].isEnabled)
    }

    /// #159: a 10 km 29 days after the start. 04 (`835:2245`) and 08 (`835:2475`) read the week that holds the race (5), never the
    /// 8-week horizon the request carries; 31 (`837:1144`) reads the engine's RACE_WEEK (`Captures/race29-*`: week 5 of 8).
    @MainActor
    func testWeeksToTheRaceAreTheRaceWeekNotThePlanLength() {
        var app = launch(["-onboardingSeed", "race29", "-onboardingStep", "raceDate", "-onboardingPhase", "form"])
        let reading = el(app, "ob-race-reading")
        XCTAssertTrue(reading.waitForExistence(timeout: 10))
        XCTAssertTrue(reading.label.contains("5 semanas até lá"), reading.label)
        attach(app, "159 04 835-2245 data da prova · 5 semanas até lá")
        for _ in 0..<3 { waitEnabled(app.buttons["ob-next"], true, "Continuar"); app.buttons["ob-next"].tap() }
        XCTAssertTrue(app.staticTexts["5 semanas até os seus 10 km"].waitForExistence(timeout: 10), "08")
        XCTAssertFalse(app.staticTexts["8 semanas até os seus 10 km"].exists)
        attach(app, "159 08 835-2475 objetivo definido · 5 semanas")
        app.terminate()
        app = launch(["-onboardingSeed", "race29", "-onboardingStep", "dataUse", "-onboardingPhase", "ready", "-afterOnboarding", "race29-onboarded"])
        let title = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '5 semanas até os 10 km'")).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 15), "31")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '8 semanas até os 10 km'")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '10 jan'")).firstMatch.exists, "the period ends with the race week")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '31 jan'")).firstMatch.exists, "not the horizon after the race")
        attach(app, "159 31 837-1144 plano pronto · 5 semanas até os 10 km")
    }

    /// Visual review P2: at an accessibility text size the value of a 31 card stacks under its label (so "Capacidade" never breaks mid-word).
    @MainActor
    func testThePlanCardsStackAtAccessibilitySizes() {
        let app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "dataUse", "-onboardingPhase", "ready", "-afterOnboarding", "lucas-onboarded",
                          "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        let text = el(app, "ob-card-text-1"), value = el(app, "ob-card-value-1")
        XCTAssertTrue(text.waitForExistence(timeout: 15))
        app.swipeUp()
        XCTAssertTrue(text.label.contains("Capacidade atual nos 10 km"), text.label)
        XCTAssertTrue(value.exists)
        XCTAssertGreaterThanOrEqual(value.frame.minY, text.frame.maxY - 1, "the value sits under the label")
        attach(app, "10 · 31 cards em texto grande")
    }

    /// `1651:2613`: "Entendi" on the age variant goes to Retomar (838:3918) with the answers kept, the same destination as the ×.
    @MainActor
    func testUnderstoodOnTheAgeVariantGoesToResume() {
        let app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "dataUse", "-onboardingPhase", "outside"])
        XCTAssertTrue(app.buttons["ob-outside-ok"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ob-outside-ok"].isEnabled)
        app.buttons["ob-outside-ok"].tap()
        XCTAssertTrue(app.buttons["ob-resume-continue"].waitForExistence(timeout: 10), "Retomar, no dead end")
    }

    /// Audit #163 P21: 04 (`835:2245`) shows no "—" row once a date is chosen (asserted); 10 (`836:390`) draws the dot over the long-run day
    /// (capture only).
    @MainActor
    func testTheDateWheelAndTheLongRunDayAsDrawn() {
        var app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "raceDate", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Quando é a prova?"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["—"].exists, "a chosen date has no unanswered row on screen")
        attach(app, "163 04 835-2245 data da prova sem linhas vazias")
        app.terminate()
        app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "longRun", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Qual é o dia da corrida mais longa?"].waitForExistence(timeout: 10))
        // Capture only: the dot is decoration (hidden from VoiceOver, the pill names the day), so no element asserts it; checked on the capture.
        attach(app, "163 10 836-390 dia do longao com o ponto")
    }

    /// #158: only the contract's own hold keeps the send (the combined gestação/parto item, D02); Rafa (no race, D03 lifted by CCP-ONB-1)
    /// builds.
    @MainActor
    func testAHeldPersonaCannotBuild() {
        var app = launch(["-onboardingSeed", "pregnancy", "-onboardingStep", "dataUse", "-onboardingPhase", "form"])
        XCTAssertTrue(app.buttons["ob-build"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["ob-build"].isEnabled)
        attach(app, "158 29 1652-2723 Seus dados · envio retido (D02)")
        app.terminate()
        app = launch(["-onboardingSeed", "rafa", "-onboardingStep", "dataUse", "-onboardingPhase", "form"])
        XCTAssertTrue(app.buttons["ob-build"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ob-build"].isEnabled, "no race: the engine's own length")
    }

    /// #158 repro (CCP-ONB-1 §X.1): "Só força" with "Dor hoje" marked is never held before the engine: "Montar meu plano" sends it and the
    /// engine's answer is "Retido por segurança" (`Captures/onboard-clinical`).
    @MainActor
    func testAClinicalSignOnASingleSportReachesTheEngine() {
        let app = launch(["-onboardingSeed", "strength-only-pain", "-onboardingStep", "dataUse", "-onboardingPhase", "form"])
        XCTAssertTrue(app.buttons["ob-build"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["ob-build"].isEnabled, "Montar meu plano")
        attach(app, "158 29 Seus dados · Só força + Dor hoje")
        app.buttons["ob-build"].tap()
        XCTAssertTrue(app.staticTexts["Por enquanto, sem treinos prescritos"].waitForExistence(timeout: 20), "838:3689")
        attach(app, "158 838-3689 Retido por segurança · Só força + Dor hoje")
    }

    /// VoiceOver labels and reading order of the safety and data screens (visual review evidence): 27, 27b, 29, Retido, 32. The tree of
    /// each screen is attached (`VoiceOver — …`); the labels a person hears must name every choice and keep the Figma's order.
    @MainActor
    func testVoiceOverLabelsOfTheSafetyAndDataScreens() {
        func tree(_ app: XCUIApplication, _ name: String) -> String {
            let t = app.debugDescription
            let a = XCTAttachment(string: t); a.name = "VoiceOver — " + name; a.lifetime = .keepAlways; add(a)
            return t
        }
        func ordered(_ t: String, _ labels: [String], _ what: String) {
            var from = t.startIndex
            for l in labels {
                guard let r = t.range(of: "'" + l, range: from..<t.endIndex) else { return XCTFail("\(what): \"\(l)\" missing or out of order") }
                from = r.upperBound
            }
        }
        var app = launch(["-onboardingSeed", "clinical", "-onboardingStep", "care", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Algum destes vale para você hoje?"].waitForExistence(timeout: 10))
        ordered(tree(app, "27 Cuidados"), ["Etapa 3 de 4 · Você", "Algum destes vale para você hoje?", "Dor hoje ao se movimentar ou treinar",
                                          "Dor que dura semanas ou piora com o esforço", "Gestação atual ou parto nos últimos 12 meses", "Nenhum destes",
                                          "Não é avaliação médica", "Continuar"], "27")
        XCTAssertTrue(app.buttons["ob-care-persistentPain"].isSelected, "the marked sign is announced as selected")
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.buttons["ob-care-confirm"].waitForExistence(timeout: 10))
        ordered(tree(app, "27b Confirmar"), ["Confirma esta resposta?", "Você marcou dor que dura semanas", "Confirmar resposta", "Revisar respostas"], "27b")
        app.terminate()
        app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "dataUse", "-onboardingPhase", "form"])
        XCTAssertTrue(app.staticTexts["Como seus dados são usados"].waitForExistence(timeout: 10))
        ordered(tree(app, "29 Seus dados"), ["Como seus dados são usados", "Treino", "Necessário", "Sinais de saúde", "Aprendizado", "Montar meu plano"], "29")
        XCTAssertEqual(app.switches["ob-consent-LEARNING"].label, "Aprendizado")
        app.terminate()
        app = launch(["-onboardingSeed", "clinical", "-onboardingStep", "dataUse", "-onboardingPhase", "held"])
        XCTAssertTrue(app.staticTexts["Por enquanto, sem treinos prescritos"].waitForExistence(timeout: 10))
        ordered(tree(app, "Retido por segurança"), ["Retido por segurança", "Por enquanto, sem treinos prescritos", "Procure um profissional de saúde.",
                                                    "Entendi", "Já posso treinar\u{00A0}·\u{00A0}declarar"], "Retido")
        app.terminate()
        app = launch(["-onboardingSeed", "lucas", "-onboardingStep", "dataUse", "-onboardingPhase", "account", "-afterOnboarding", "lucas-onboarded"])
        XCTAssertTrue(app.buttons["ob-continue-here"].waitForExistence(timeout: 15))
        let sheet = tree(app, "32 Seu plano fica neste iPhone")
        for dead in ["Já tenho conta", "Em breve", "Continuar com a Apple", "Continuar com o Google", "Continuar com e-mail", "indisponível"] {
            XCTAssertFalse(sheet.contains(dead), "#174 A: no dead account control (\(dead))")
        }
        ordered(sheet, ["Seu plano fica neste iPhone", "Nesta versão não há conta.", "Continuar neste iPhone",
                                                              "Ao continuar, você aceita os Termos de uso e a Política de privacidade."], "32")
    }
}
