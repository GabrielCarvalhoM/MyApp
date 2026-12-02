import XCTest

/// QRE #188 P1-1 and SSCTR_PRESTART_NOTICE (02/12) C1/C4: before the plan's first day the safety path is closed (`PlanStart.signsRoute`). An
/// unplanned run stays allowed then, and a "Sim" to its symptom question asks the engine's five urgent signs on the report itself (never
/// "Não estou 100%", never `nf-held`): one "sim" shows the interim instruction, every line "não" the neutral line; "Salvar" waits for all
/// five; the report is saved.
final class PreStartSafetyUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private static let urgent = ["chestPainPressureOrTightness", "breathlessAtRest", "palpitationsAtRest", "faintingOrDizziness",
                                 "breathlessChestDizzyOrRacingWithExercise"]

    @MainActor
    func testBeforeTheStartASymptomAsksTheUrgentSignsOnTheReport() {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "i178-thu-onboarded", "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
        func shot(_ name: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
        /// Scrolls either way until `e` can be tapped (the report is longer than the screen).
        func reach(_ e: XCUIElement) {
            var tries = 0
            while !e.isHittable && tries < 10 { e.frame.midY < app.frame.midY ? app.swipeDown() : app.swipeUp(); tries += 1 }
        }
        func answer(_ sign: String, _ yes: Bool) { let b = app.buttons["sign-\(sign)-\(yes ? "yes" : "no")"]; reach(b); b.tap() }
        XCTAssertTrue(app.buttons["tab-add"].waitForExistence(timeout: 15))
        app.buttons["tab-add"].tap()
        XCTAssertTrue(app.buttons["add-run-now"].waitForExistence(timeout: 5), "an unplanned run stays allowed before the start")
        app.buttons["add-run-now"].tap()
        XCTAssertTrue(el("run-timer").waitForExistence(timeout: 10))
        if !app.buttons["run-finish"].exists { app.buttons["run-pause"].tap() }
        app.buttons["run-finish"].tap()
        app.buttons["run-finish-confirm"].firstMatch.tap()
        XCTAssertTrue(el("screen-report").waitForExistence(timeout: 5))

        // "Sim": the five lines, nothing decided yet, never the flow or a hold.
        app.buttons["report-unusual-yes"].tap()
        XCTAssertTrue(el("prestart-signs").waitForExistence(timeout: 5), "the five urgent lines on the report")
        for s in Self.urgent { XCTAssertTrue(app.buttons["sign-\(s)-no"].exists, s) }
        XCTAssertFalse(el("prestart-urgent").exists, "a broad 'Sim' alone is not urgent (C1)")
        XCTAssertFalse(el("flow-not-feeling-100").exists)
        XCTAssertFalse(el("nf-held").exists)
        shot("i188 prestart linhas de sinais")

        // One urgent "sim": the notice; "Não" to the broad question keeps it (C4: only that line changes it).
        answer("breathlessAtRest", true)
        XCTAssertTrue(el("prestart-urgent").waitForExistence(timeout: 5))
        XCTAssertTrue(el("prestart-urgent").label.contains("Pare agora e procure atendimento médico urgente"), el("prestart-urgent").label)
        let no = app.buttons["report-unusual-no"]; reach(no); no.tap()
        XCTAssertTrue(el("prestart-urgent").exists && el("prestart-signs").exists, "the urgent answer stands until its own line changes")
        shot("i188 prestart sinal urgente sim")

        // Every line "não": the neutral line only; "Salvar" waits for the five answers.
        let yes = app.buttons["report-unusual-yes"]; reach(yes); yes.tap()
        answer("breathlessAtRest", false)
        XCTAssertFalse(el("prestart-urgent").exists)
        answerReportScreen(app)
        let save = app.buttons["report-save"]
        for s in Self.urgent where s != "breathlessAtRest" {
            reach(save)
            XCTAssertFalse(save.isEnabled, "an unanswered line is never 'não'")
            answer(s, false)
        }
        XCTAssertTrue(el("prestart-neutral").waitForExistence(timeout: 5))
        XCTAssertFalse(el("prestart-neutral").label.contains("Urgente"))
        reach(el("prestart-neutral"))
        shot("i188 prestart tudo nao")
        reach(save)
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let saved = el("report-saved"), screen = el("report-screen-required")
        XCTAssertTrue(saved.waitForExistence(timeout: 10) || screen.exists, "the report is answered: saved, or a screen required")
        if screen.exists {
            reach(screen.buttons.firstMatch)
            screen.buttons.firstMatch.tap()
            XCTAssertFalse(el("flow-not-feeling-100").waitForExistence(timeout: 3), "'Responder à triagem' keeps the path closed (C3)")
            XCTAssertTrue(el("prestart-signs").exists)
        }
        XCTAssertFalse(el("nf-held").exists)
        XCTAssertFalse(el("report-prestart-professional").exists, "no flag 'sim', no professional banner")
    }
}
