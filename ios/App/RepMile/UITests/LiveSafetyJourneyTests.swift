import XCTest

/// #18 / #148: the safety journeys walked like an athlete through the LIVE composition (real engine through CoachingHost/JSC, real ports, no
/// `-scenario`, a fresh isolated install per test, #83): "Não estou 100%" with every sign "não", "não posso neste dia", a red flag and the
/// readiness declaration (#72), and the onboarding's own choices against the engine's INVALID_INPUT (#61). A named screenshot at each step
/// (kept always); every journey ends by erasing the account. Each #72 path has its own install: on the day of onboarding the plan is not due
/// yet (it starts on the next Monday, device clock) and every answer of the engine changes what the next path would meet.
final class LiveSafetyJourneyTests: LiveTestCase {
    // MARK: #72

    @MainActor
    private func openNotFeeling(_ app: XCUIApplication, _ condition: String) {
        backToTabs(app)
        if !el(app, "today-changed").exists { app.buttons["tab-today"].tap() }
        tapScrolling(app, el(app, "today-changed"))
        XCTAssertTrue(app.buttons["changes-not-feeling"].waitForExistence(timeout: 10))
        app.buttons["changes-not-feeling"].tap()
        XCTAssertTrue(el(app, "flow-not-feeling-100").waitForExistence(timeout: 10))
        app.buttons["condition-\(condition)"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sign-'")).firstMatch.waitForExistence(timeout: 30),
                      "the real engine's signs for \(condition)")
    }

    /// Every sign the engine asked, answered "não" in on-screen order.
    @MainActor
    private func answerEverySignNo(_ app: XCUIApplication) -> Int {
        let ids = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sign-' AND identifier ENDSWITH '-no'")).allElementsBoundByIndex.map(\.identifier)
        for id in ids { tapScrolling(app, app.buttons[id]) }
        return ids.count
    }

    /// #72: "Não estou 100%" with every sign "não" and the screen reaches the real engine, and the engine's answer is what the athlete reads.
    /// On the day of onboarding the plan is not due yet and the engine answers HOLD (ok, nothing recorded; CoachingCore replay).
    /// FAILS until #160: the app shows that answer as the operational error (see the PRODUCT FINDING below).
    @MainActor
    func testNotFeeling100WithEverySignNoShowsTheEnginesAnswer() {
        let app = launch()
        assertOnboarding(app, "72a — boas-vindas")
        enroll(app, "72a")

        openNotFeeling(app, "MINOR_DISCOMFORT")
        let asked = answerEverySignNo(app)
        XCTAssertGreaterThan(asked, 0)
        let send = app.buttons["nf-send"]
        scrollToReach(app, send)
        XCTAssertFalse(send.isEnabled, "every sign answered, the screen not: nothing is sent")
        answerReportScreen(app)
        let intent = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'intent-'")).firstMatch
        if intent.exists { tapScrolling(app, intent) }
        attach(app, "72a — Não estou 100%: \(asked) sinais \"não\" e triagem")
        tapScrolling(app, send)
        let kept = first(app, of: ["nf-kept", "nf-modified", "nf-blocked", "nf-needs-answers"])
        attach(app, "72a — Não estou 100%, todos \"não\": \(kept ?? "sem resposta")")
        // PRODUCT FINDING #160 (found by #18): before week 1 the real engine answers this declaration HOLD (CoachingCore replay, ok: true, nothing
        // recorded); `NotFeeling100ViewModel.outcome` maps every status but KEEP/MODIFY/ASK to `.failed`, so the athlete reads the operational
        // error "Não deu certo agora / O registro não respondeu como esperado" for an answer the record gave. Recorded, and the journey goes on
        // so the other paths are still observed.
        continueAfterFailure = true
        XCTAssertNotNil(kept, "the engine's answer is shown as the engine's answer (plan kept, changed, paused or a question)")
        XCTAssertFalse(app.staticTexts["Não deu certo agora"].exists, "#160: an answer of the engine is never shown as an operational error")
        continueAfterFailure = false
        closeSheet(app)
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        attach(app, "72a — Hoje depois da resposta")
        eraseAccount(app, "72a")
        app.terminate()
    }

    /// #72: on a fresh plan, "não posso neste dia" reaches the engine with the eligibility screen (the only gate) and the engine's answer is
    /// shown (on the day of onboarding: the question it asks first, "Falta uma resposta sua").
    @MainActor
    func testUnavailableDayReachesTheEngineWithTheScreen() {
        let app = launch()
        assertOnboarding(app, "72b — boas-vindas")
        enroll(app, "72b")

        let id = openPlannedSession(app, sport: "run")
        let cant = app.buttons["session-cant-this-day"]
        XCTAssertTrue(cant.waitForExistence(timeout: 10))
        tapScrolling(app, cant)
        let moveSend = app.buttons["move-send"]
        XCTAssertTrue(moveSend.waitForExistence(timeout: 10))
        XCTAssertFalse(moveSend.isEnabled, "#72: the screen is the gate")
        answerReportScreen(app)
        attach(app, "72b — não posso neste dia (\(id)): triagem respondida")
        tapScrolling(app, moveSend)
        let moved = first(app, of: ["move-accept", "move-proposal-unavailable", "move-needs-input", "move-blocked", "move-accepted"])
        attach(app, "72b — não posso neste dia: resposta do motor \(moved ?? "sem resposta")")
        XCTAssertNotNil(moved, "the engine's answer to the unavailable day is shown")
        XCTAssertNotEqual(moved, "move-blocked", "all \"não\" is no clinical route")
        if moved == "move-accept", app.buttons["move-accept"].isEnabled {
            app.buttons["move-accept"].tap()
            XCTAssertTrue(el(app, "move-accepted").waitForExistence(timeout: 30), "the proposal the athlete confirmed is applied")
            attach(app, "72b — não posso neste dia: proposta confirmada")
        }
        closeSheet(app)
        backToTabs(app)
        app.buttons["tab-today"].tap()
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        attach(app, "72b — Hoje depois da resposta")
        eraseAccount(app, "72b")
        app.terminate()
    }

    /// #72: on a fresh plan, "Não estou 100%" with a red-flag sign answered "sim" (chest pain) and the screen shows the safety state the
    /// engine returns, and the readiness declaration (the only way out of that hold) reaches the engine with its signs and the screen.
    /// FAILS until #161 (engine) and #160 (app): before week 1 the engine answers the red flag HOLD with no clinical route (CoachingCore
    /// replay: HOLD on the day before the start, CLINICAL_HUMAN_REQUIRED on the start day), and the app shows "Não deu certo agora"; the
    /// readiness part waits for that hold and runs once the safety state is shown.
    @MainActor
    func testRedFlagShowsTheSafetyStateAndReadinessReachesTheEngine() {
        let app = launch()
        assertOnboarding(app, "72c — boas-vindas")
        enroll(app, "72c")

        openNotFeeling(app, "MILD_ILLNESS")
        let chest = app.buttons["sign-chestPainPressureOrTightness-yes"]
        XCTAssertTrue(chest.exists, "the engine asks the chest-pain sign")
        tapScrolling(app, chest)
        answerReportScreen(app)
        let redSend = app.buttons["nf-send"]
        scrollToReach(app, redSend)
        XCTAssertTrue(redSend.isEnabled, "a red flag waits for nothing but the screen")
        attach(app, "72c — sinal \"sim\" (dor no peito) e triagem")
        redSend.tap()
        let red = first(app, of: ["nf-blocked", "nf-kept", "nf-modified", "nf-needs-answers"])
        attach(app, "72c — sinal \"sim\": \(red ?? "sem resposta")")
        XCTAssertEqual(red, "nf-blocked", "#161/#160: the engine's clinical route is shown")
        closeSheet(app)
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        let pause = app.buttons["Estou pronto para voltar"].firstMatch
        XCTAssertTrue(pause.waitForExistence(timeout: 30), "Hoje shows the hold with its way out")
        XCTAssertFalse(app.buttons["today-start"].exists, "nothing starts under the hold")
        attach(app, "72c — Hoje em pausa por segurança")

        // 2. The readiness declaration with the 15 signs and the screen.
        tapScrolling(app, pause)
        XCTAssertTrue(el(app, "flow-readiness").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["readiness-recovered-yes"].waitForExistence(timeout: 30), "the engine's readiness set")
        app.buttons["readiness-recovered-yes"].tap()
        let signs = answerEverySignNo(app)
        let ready = app.buttons["readiness-send"]
        scrollToReach(app, ready)
        XCTAssertFalse(ready.isEnabled, "without the screen the engine cannot release the hold")
        answerReportScreen(app)
        attach(app, "72c — prontidão: \(signs) sinais \"não\" e triagem")
        tapScrolling(app, ready)
        let readiness = first(app, of: ["readiness-returning", "readiness-still-blocked", "readiness-needs-answers"])
        attach(app, "72c — prontidão: \(readiness ?? "sem resposta")")
        XCTAssertNotNil(readiness, "the engine's answer to the readiness declaration is shown")
        closeSheet(app)
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        attach(app, "72c — Hoje depois da prontidão")
        eraseAccount(app, "72c")
        app.terminate()
    }

    // MARK: #61

    /// #61: the onboarding cannot go on before the athlete chooses the race date and the plan length; a race date outside a plan of the
    /// chosen length (the 15th two months ahead, a 4-week plan) is refused by the real engine as INVALID_INPUT and shown as such; the
    /// athlete reviews, chooses 12 weeks and the engine builds the plan.
    @MainActor
    func testOnboardingRequiresThePlanChoicesAndShowsTheEnginesInvalidInput() {
        let app = launch()
        assertOnboarding(app, "61 — boas-vindas")
        answerOnboarding(app, raceMonthsAhead: 2, weeks: 4, requireChoices: true)
        let outcome = first(app, of: ["ob-invalid-input", "ob-created"], timeout: 60)
        attach(app, "61 — resposta do motor: \(outcome ?? "sem resposta")")
        XCTAssertEqual(outcome, "ob-invalid-input", "the real engine refuses a race outside a 4-week plan")
        XCTAssertFalse(el(app, "ob-created").exists)
        XCTAssertFalse(app.buttons["tab-today"].exists, "no plan, no Hoje")

        // Review: the answers are kept; the athlete chooses 12 weeks and sends again.
        app.buttons["ob-invalid-review"].tap()
        XCTAssertTrue(app.buttons["ob-next"].waitForExistence(timeout: 10), "back in the form")
        var steps = 0
        while app.buttons["ob-next"].exists && steps < 12 {
            if app.staticTexts["Sua semana"].exists {
                tapScrolling(app, app.buttons["chip-12"])
                attach(app, "61 — revisão: 12 semanas")
            }
            tapNext(app, expecting: nil, "review step \(steps)")
            steps += 1
            _ = first(app, of: ["ob-building", "ob-outcome"], timeout: 1)
        }
        XCTAssertTrue(el(app, "ob-created").waitForExistence(timeout: 60), "the real engine built the plan after the review")
        attach(app, "61 — plano criado depois da revisão")
        app.buttons["ob-open"].tap()
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 30))
        eraseAccount(app, "61")
        app.terminate()
    }
}
