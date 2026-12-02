import XCTest

/// #18 / #148: the issues' scenarios walked like an athlete through the LIVE composition (real engine through CoachingHost/JSC, real ports,
/// no `-scenario`, a fresh isolated install per test, #83). Each step is a named screenshot (kept always); where the issue is about
/// persistence the process is terminated and relaunched on the same install and the state is read again. Every journey enrols through the
/// live onboarding driver (`enroll`) and ends by erasing the account.
///
/// These journeys run on the day of onboarding with "Próxima segunda-feira" on 11b: the plan starts on the next Monday, so no planned session is due
/// yet and a report of one is answered HOLD and recorded nowhere. They prove what the athlete meets that day (nothing is invented in
/// History). The due-day halves of #68 / #37 (recorded, then in History after a relaunch) are `LiveDueJourneyTests`; the safety journeys
/// (#72, #61) are `LiveSafetyJourneyTests`.
final class LiveJourneyTests: LiveTestCase {
    // MARK: #68 / #37 before the plan starts

    /// The real record after a relaunch on the same install: History holds nothing (nothing was recorded, nothing is invented), then the
    /// account is erased.
    @MainActor
    private func assertNothingInHistoryAfterRelaunch(_ app: XCUIApplication, _ tag: String) {
        let again = relaunch(app)
        XCTAssertFalse(el(again, "screen-report").waitForExistence(timeout: 3), "a report left unsaved does not come back")
        let rows = historyRows(again)
        XCTAssertTrue(el(again, "history-empty").waitForExistence(timeout: 10), "nothing was recorded, nothing is invented")
        XCTAssertEqual(rows.count, 0)
        attach(again, "\(tag) — histórico depois de reabrir: vazio")
        eraseAccount(again, tag)
        again.terminate()
    }

    /// #68 on the day of onboarding: a planned run (next week's) recorded with the live recorder and reported with the athlete's own values
    /// (5 min, RPE 4) waits for the eligibility screen, reaches the real engine and is NOT recorded (not due: HOLD); after a relaunch History
    /// holds nothing. That next week's session can be started today at all is #162 (startability ignores the session date); this journey
    /// asserts only what the athlete meets, and nothing here depends on #162 staying open.
    @MainActor
    func testPlannedRunNotYetDueReachesTheEngineAndNothingIsInventedInHistory() {
        let app = launch()
        assertOnboarding(app, "68 — boas-vindas")
        enroll(app, "68")
        let run = openPlannedSession(app, sport: "run")
        attach(app, "68 — corrida planejada \(run) (semana 1, ainda não chegou)")
        let start = app.buttons["session-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        guard start.isEnabled else {
            // #162 fixed: a session not yet due cannot be started. What the athlete reads, then the empty History.
            attach(app, "68 — corrida da semana que vem: não começa hoje (#162)")
            return assertNothingInHistoryAfterRelaunch(app, "68")
        }
        start.tap()
        XCTAssertTrue(el(app, "run-timer").waitForExistence(timeout: 10), "a recording of the planned run started")
        reportPlannedRun(app, minutes: 5, rpe: 4)
        let reported = first(app, of: ["report-saved", "report-not-kept", "report-blocked", "report-screen-required"])
        attach(app, "68 — relato da corrida planejada: \(reported ?? "sem resposta")")
        XCTAssertEqual(reported, "report-not-kept", "the engine records no report of a session not yet due (HOLD)")
        XCTAssertFalse(app.buttons["report-done"].exists, "a report that was not kept is not closed as saved")
        tapScrolling(app, app.buttons["report-leave"])
        let leave = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Sair sem salvar", "report-leave")).firstMatch
        XCTAssertTrue(leave.waitForExistence(timeout: 10))
        leave.tap()
        XCTAssertTrue(el(app, "screen-report").waitForNonExistence(timeout: 10))
        backToTabs(app)
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "screen-plan").waitForExistence(timeout: 10))
        attach(app, "68 — plano depois da resposta do motor")
        assertNothingInHistoryAfterRelaunch(app, "68")
    }

    /// #37 / #68 on the day of onboarding: a planned strength session logged in part (one set as prescribed, one by its repetitions, every
    /// other set unstated) waits for the eligibility screen, reaches the real engine and is NOT recorded (not due: HOLD); after a relaunch
    /// History holds nothing, so no set was imputed.
    @MainActor
    func testPartialStrengthLogNotYetDueReachesTheEngineAndNothingIsImputedInHistory() {
        let app = launch()
        assertOnboarding(app, "37 — boas-vindas")
        enroll(app, "37")
        let strength = openPlannedSession(app, sport: "str")
        attach(app, "37 — força planejada \(strength)")
        let start = app.buttons["session-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        guard start.isEnabled else {
            attach(app, "37 — força da semana que vem: não começa hoje (#162)")
            return assertNothingInHistoryAfterRelaunch(app, "37")
        }
        start.tap()
        _ = logStrengthInPart(app, "37")
        let send = app.buttons["strength-save"]
        scrollToReach(app, send)
        XCTAssertFalse(send.isEnabled, "#68: no screen answered, nothing is sent")
        answerReportScreen(app)
        tapScrolling(app, send)
        let logged = first(app, of: ["strength-saved", "strength-not-kept", "strength-blocked", "strength-failed"])
        attach(app, "37 — registro de força: \(logged ?? "sem resposta")")
        XCTAssertEqual(logged, "strength-not-kept", "the engine records no log of a session not yet due (HOLD)")
        closeSheet(app)
        backToTabs(app)
        assertNothingInHistoryAfterRelaunch(app, "37")
    }

    // MARK: #58

    @MainActor
    private func openZones(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["open-profile"].waitForExistence(timeout: 30))
        app.buttons["open-profile"].tap()
        let zones = app.buttons["profile-hr-zones"]
        XCTAssertTrue(zones.waitForExistence(timeout: 10))
        tapScrolling(app, zones)
        XCTAssertTrue(el(app, "screen-hr-zones").waitForExistence(timeout: 10))
    }
    @MainActor
    private func zoneLabels(_ app: XCUIApplication) -> String {
        ["Z1", "Z2", "Z3", "Z4", "Z5"].map { el(app, "hr-zone-\($0)").label }.joined(separator: " | ")
    }

    /// #58: a declared maximum heart rate is saved by the engine, the zones are read again from it and shown; a relaunch reads the same; a
    /// consent withdrawn in the profile is recorded and shown with no error.
    @MainActor
    func testDeclaredMaximumHeartRateRereadsTheZonesAndSurvivesARelaunch() {
        let app = launch()
        assertOnboarding(app, "58 — boas-vindas")
        enroll(app, "58")
        openZones(app)
        XCTAssertTrue(el(app, "hr-zones").waitForExistence(timeout: 10), "the engine's zones for the athlete's age")
        let before = zoneLabels(app)
        XCTAssertEqual(el(app, "hr-reference").label, "Estimada pela sua idade: 32 anos → 188 bpm")
        attach(app, "58 — zonas pela idade")
        app.buttons["hr-enter-max"].tap()
        let field = app.textFields["hr-max-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("195")
        app.buttons["hr-save"].tap()
        XCTAssertTrue(app.staticTexts["Salvo. As zonas passam a usar o que você informou."].waitForExistence(timeout: 30))
        attach(app, "58 — FC máxima 195 salva")
        closeSheet(app)
        let reference = el(app, "hr-reference")
        let declared = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Máxima informada por você: 195 bpm"), object: reference)
        XCTAssertEqual(XCTWaiter.wait(for: [declared], timeout: 30), .completed, "the zones were read again from the declared maximum")
        let after = zoneLabels(app)
        XCTAssertNotEqual(after, before, "the engine's zones changed with the maximum")
        for _ in 0..<3 where !reference.isHittable { app.swipeDown() }
        attach(app, "58 — zonas relidas da FC máxima informada")

        let again = relaunch(app)
        openZones(again)
        XCTAssertTrue(el(again, "hr-zones").waitForExistence(timeout: 10))
        XCTAssertEqual(el(again, "hr-reference").label, "Máxima informada por você: 195 bpm", "the declared maximum survives a relaunch")
        XCTAssertEqual(zoneLabels(again), after)
        attach(again, "58 — depois de reabrir: FC máxima 195")
        again.navigationBars.buttons.firstMatch.tap()
        // #163 B5 (front C): consents live in Perfil → Dados e privacidade, one menu per purpose until a write is recorded.
        let privacy = again.buttons["profile-data-privacy"]
        XCTAssertTrue(privacy.waitForExistence(timeout: 10))
        tapScrolling(again, privacy)
        XCTAssertTrue(el(again, "screen-data-privacy").waitForExistence(timeout: 10))
        let menu = el(again, "consent-menu-LEARNING")
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        tapScrolling(again, menu)
        let revoke = again.buttons["Retirar consentimento"].firstMatch
        XCTAssertTrue(revoke.waitForExistence(timeout: 10))
        revoke.tap()
        let sw = el(again, "consent-switch-LEARNING")
        XCTAssertTrue(sw.waitForExistence(timeout: 30), "the real engine recorded the revocation")
        XCTAssertEqual(sw.value as? String, "Desligado")
        XCTAssertFalse(el(again, "consent-failed-LEARNING").exists)
        XCTAssertFalse(el(again, "state-operational-error").exists)
        attach(again, "58 — consentimento registrado sem erro")
        again.buttons["privacy-back"].tap()   // Dados e privacidade has its own back control, no navigation bar
        eraseAccount(again, "58")
        again.terminate()
    }
}

/// The report and log steps both #68 / #37 journeys take (before and on the due day).
extension LiveTestCase {
    /// A recording of a planned run is paused and finished; the report gets the athlete's own minutes and RPE and the eligibility screen,
    /// and is sent. A planned run is never asked the unplanned question, and nothing is sent before the screen (#68).
    @MainActor
    func reportPlannedRun(_ app: XCUIApplication, minutes: Int, rpe: Int) {
        app.buttons["run-pause"].tap()
        XCTAssertTrue(app.staticTexts["Pausada"].waitForExistence(timeout: 5))
        app.buttons["run-finish"].tap()
        app.buttons["run-finish-confirm"].firstMatch.tap()
        XCTAssertTrue(el(app, "screen-report").waitForExistence(timeout: 10))
        XCTAssertFalse(el(app, "report-unusual-no").exists, "a planned run is not asked the unplanned question")
        let stepper = app.steppers["report-minutes"], inc = stepper.buttons.element(boundBy: 1)
        // The stepper's value is the athlete's minutes (it starts at the recording's own, at least 1).
        for _ in 0..<12 where (stepper.value as? String) != "\(minutes)" { inc.tap() }
        XCTAssertEqual(stepper.value as? String, "\(minutes)", "the athlete stated \(minutes) min")
        tapScrolling(app, app.buttons["report-rpe-\(rpe)"])
        let save = app.buttons["report-save"]
        scrollToReach(app, save)
        XCTAssertFalse(save.isEnabled, "#68: no screen answered, nothing is sent")
        answerReportScreen(app)
        tapScrolling(app, save)
    }

    /// The strength log of a planned session, in part: set 1 of the first exercise as prescribed, set 2 by its repetitions (3), every
    /// other set unstated, 30 min. Returns the exercise id. Nothing is pre-filled as done.
    @MainActor
    func logStrengthInPart(_ app: XCUIApplication, _ tag: String) -> String {
        XCTAssertTrue(el(app, "screen-strength-log").waitForExistence(timeout: 10))
        let firstSet = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'set-' AND identifier ENDSWITH '-0'")).firstMatch
        XCTAssertTrue(firstSet.waitForExistence(timeout: 10))
        XCTAssertEqual(firstSet.value as? String, "não registrada", "no set is pre-filled as done")
        let exercise = String(firstSet.identifier.dropFirst("set-".count).dropLast("-0".count))
        firstSet.tap()
        XCTAssertTrue(((firstSet.value as? String) ?? "").hasPrefix("registrada, "), "set 1 stated as prescribed")
        let reps = app.steppers["reps-\(exercise)-1"]
        XCTAssertTrue(reps.exists, "the exercise has a second set")
        for _ in 0..<3 { reps.buttons.element(boundBy: 1).tap() }
        XCTAssertEqual(app.buttons["set-\(exercise)-1"].value as? String, "registrada, 3 repetições")
        // The athlete's 30 min, five at a time: each step is read back from the stepper.
        let minutes = app.steppers["strength-minutes"]
        let more = minutes.buttons.element(boundBy: 1)
        scrollToReach(app, more)
        for step in 1...6 {
            more.tap()
            let stated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "\(step * 5)"), object: minutes)
            XCTAssertEqual(XCTWaiter.wait(for: [stated], timeout: 5), .completed, "the athlete stated \(step * 5) min")
        }
        attach(app, "\(tag) — força: registro parcial (2 séries declaradas)")
        return exercise
    }
}
