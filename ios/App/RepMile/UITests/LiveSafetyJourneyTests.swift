import XCTest

/// #18 / #148: the safety journeys walked like an athlete through the LIVE composition (real engine through CoachingHost/JSC, real ports, no
/// `-scenario`, a fresh isolated install per test, #83): "Não estou 100%" with every sign "não", "não posso neste dia", a red flag and the
/// readiness declaration (#72), and the onboarding's own choices (#61). A named screenshot at each step (kept always); every journey ends by
/// erasing the account. The #72 paths choose "Hoje" on 11b (the plan starts today, device clock): before the plan's first day "Algo mudou
/// antes de começar?" and "Não posso neste dia" are closed until #161 (front C, QRE #187 P1-2 / P2-2), so a plan from the next Monday has no
/// way into them. Each #72 path has its own install, since every answer of the engine changes what the next path would meet. The red flag on a DUE day
/// (the urgent hold, `805:492`) is `LiveDueJourneyTests`.
final class LiveSafetyJourneyTests: LiveTestCase {
    /// The standard week, the plan starting today (11b "Hoje").
    private let startedToday = LiveWeek(startsToday: true)
    // MARK: #72

    /// #72: "Não estou 100%" with every sign "não" and the screen reaches the real engine, and the engine's answer is what the athlete reads.
    /// #160 (front C, PR #165, `nf-held`, integrated by sync C 5): every answer of the engine, HOLD included, is shown as the engine's answer,
    /// never as "Não deu certo agora". The plan starts today (11b "Hoje"): before week 1 this entry is closed until #161.
    @MainActor
    func testNotFeeling100WithEverySignNoShowsTheEnginesAnswer() {
        let app = launch()
        assertOnboarding(app, "72a — boas-vindas")
        enroll(app, "72a", week: startedToday)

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
        // Every sign "não": the engine's clinical route (`nf-blocked`) is never an accepted answer here (QRE #185 P3-2).
        let kept = first(app, of: ["nf-kept", "nf-modified", "nf-needs-answers", "nf-held", "nf-blocked"])
        attach(app, "72a — Não estou 100%, todos \"não\": \(kept ?? "sem resposta")")
        XCTAssertNotNil(kept, "the engine's answer is shown as the engine's answer (kept, changed, held or a question)")
        XCTAssertNotEqual(kept, "nf-blocked", "no sign stated: no clinical route")
        XCTAssertFalse(app.staticTexts["Não deu certo agora"].exists, "#160: an answer of the engine is never shown as an operational error")
        closeSheet(app)
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        attach(app, "72a — Hoje depois da resposta")
        eraseAccount(app, "72a")
        app.terminate()
    }

    /// #72: on a fresh plan, "não posso neste dia" reaches the engine with the eligibility screen (the only gate) and the engine's answer is
    /// shown.
    @MainActor
    func testUnavailableDayReachesTheEngineWithTheScreen() {
        let app = launch()
        assertOnboarding(app, "72b — boas-vindas")
        enroll(app, "72b", week: startedToday)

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

    /// #72 before week 1: "Não estou 100%" with a red-flag sign answered "sim" (chest pain) and the screen shows the safety state the engine
    /// returns. FAILS until #161 (engine) and #160 (app): before week 1 the engine answers the red flag HOLD with no clinical route
    /// (CoachingCore replay: HOLD on the day before the start, CLINICAL_HUMAN_REQUIRED on the start day) and the app shows "Não deu certo
    /// agora". The same sign on a due day, and the readiness declaration after it, is `LiveDueJourneyTests.testRedFlagOnADueDay…`.
    @MainActor
    func testRedFlagShowsTheSafetyStateAndReadinessReachesTheEngine() {
        let app = launch()
        assertOnboarding(app, "72c — boas-vindas")
        enroll(app, "72c", week: startedToday)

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
        let red = first(app, of: ["nf-blocked", "nf-kept", "nf-modified", "nf-needs-answers", "nf-held"])
        attach(app, "72c — sinal \"sim\": \(red ?? "sem resposta")")
        XCTAssertEqual(red, "nf-blocked", "#161/#160: the engine's clinical route is shown")
        closeSheet(app)
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        readiness(app, "72c")
        eraseAccount(app, "72c")
        app.terminate()
    }

    // MARK: #61

    /// #61 on the new onboarding (#101): 04 cannot be left before the athlete chooses the race day (no default), and a race day beyond the
    /// longest plan (16 weeks) is held on 04 (`838:3864`) before it can reach the engine; the athlete picks a day inside it and the real
    /// engine builds the plan. The engine's INVALID_INPUT for a race outside the plan is no longer reachable from the app: 04 holds it.
    @MainActor
    func testOnboardingRequiresTheRaceDayAndHoldsARaceBeyondThePlan() {
        let app = launch()
        assertOnboarding(app, "61 — boas-vindas")
        enroll(app, "61", atRaceDate: { app in
            XCTAssertFalse(app.buttons["ob-next"].isEnabled, "#61: no default race day, the athlete chooses")
            self.attach(app, "61 — 04 sem data da prova: não continua")
            // #178 (front C): 04 holds a race no start of 11b (today to +28 days) fits in 16 weeks, so beyond is past today + 140 days.
            self.chooseRaceDate(app, daysAhead: 160, beyond: true)
            XCTAssertFalse(app.buttons["ob-next"].isEnabled, "838:3864: a race beyond 16 weeks is held on 04")
            self.attach(app, "61 — 04 prova além de 16 semanas: não continua (838:3864)")
        })
        XCTAssertFalse(el(app, "ob-invalid-input").exists)
        eraseAccount(app, "61")
        app.terminate()
    }
}

extension LiveTestCase {
    /// "Não estou 100%" from Hoje ("Algo mudou?"), the condition marked, then the real engine's signs for it.
    @MainActor
    func openNotFeeling(_ app: XCUIApplication, _ condition: String) {
        backToTabs(app)
        if !el(app, "today-changed").exists { app.buttons["tab-today"].tap() }
        XCTAssertTrue(scrollClearOfTabBar(app, el(app, "today-changed")), "#99: above the tab bar area (880:4403)")
        el(app, "today-changed").tap()
        XCTAssertTrue(app.buttons["changes-not-feeling"].waitForExistence(timeout: 10))
        app.buttons["changes-not-feeling"].tap()
        XCTAssertTrue(el(app, "flow-not-feeling-100").waitForExistence(timeout: 10))
        app.buttons["condition-\(condition)"].tap()
        app.buttons["nf-continue"].tap()   // 843:1631: mark, then "Continuar"
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sign-'")).firstMatch.waitForExistence(timeout: 30),
                      "the real engine's signs for \(condition)")
    }

    /// Every sign the engine asked, answered "não" in on-screen order.
    @MainActor
    func answerEverySignNo(_ app: XCUIApplication) -> Int {
        let ids = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'sign-' AND identifier ENDSWITH '-no'")).allElementsBoundByIndex.map(\.identifier)
        for id in ids { tapScrolling(app, app.buttons[id]) }
        return ids.count
    }

    /// Hoje under the safety hold, then the readiness declaration (the hold's way out, `hold-declare`) with every sign "não" and the screen;
    /// the engine's answer is shown.
    @MainActor
    func readiness(_ app: XCUIApplication, _ tag: String) {
        let declare = app.buttons["hold-declare"]
        XCTAssertTrue(declare.waitForExistence(timeout: 30), "Hoje shows the hold with its way out")
        XCTAssertFalse(app.buttons["today-start"].exists, "nothing starts under the hold")
        attach(app, "\(tag) — Hoje em pausa por segurança")
        scrollClearOfTabBar(app, declare)   // #163 I14 (front C): "Como voltar" sits above it, the tab bar can cover it
        declare.tap()
        XCTAssertTrue(el(app, "flow-readiness").waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["readiness-recovered-yes"].waitForExistence(timeout: 30), "the engine's readiness set")
        app.buttons["readiness-recovered-yes"].tap()
        let signs = answerEverySignNo(app)
        let ready = app.buttons["readiness-send"]
        scrollToReach(app, ready)
        XCTAssertFalse(ready.isEnabled, "without the screen the engine cannot release the hold")
        answerReportScreen(app)
        attach(app, "\(tag) — prontidão: \(signs) sinais \"não\" e triagem")
        tapScrolling(app, ready)
        let answer = first(app, of: ["readiness-returning", "readiness-still-blocked", "readiness-needs-answers"])
        attach(app, "\(tag) — prontidão: \(answer ?? "sem resposta")")
        XCTAssertNotNil(answer, "the engine's answer to the readiness declaration is shown")
        closeSheet(app)
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        attach(app, "\(tag) — Hoje depois da prontidão")
    }
}
