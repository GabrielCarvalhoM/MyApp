import XCTest

/// #18 / #148: the journeys that need a session DUE on the real clock, through the live composition (real engine through
/// CoachingHost/JSC, real ports, no `-scenario`, a fresh isolated install per test, #83). Each chooses "Hoje" on 11b (#178): the
/// onboarding sends a plan that starts today, so the plan's day 0 is today; the engine and the `DeviceClock` are the
/// real ones. A named screenshot at each step (kept always); where the issue is about persistence the process is terminated and
/// relaunched on the same install. Every journey ends by erasing the account.
///
/// - #68 / #37: a due planned run and a partial strength log are recorded by the engine, then shown in History after a relaunch.
/// - #99: a red flag on a due day reaches the urgent hold (`805:492`) on Hoje, kept after a relaunch, and the readiness declaration.
/// - #102 / #122: Plano and a run and a strength session's detail, and the race card on Hoje on a 12-week plan.
final class LiveDueJourneyTests: LiveTestCase {
    /// A run due today (day 0), strength on days 1 and 3.
    private let runToday = LiveWeek(runDays: [0, 2, 4], strengthDays: [1, 3], longRunDay: 4, startsToday: true)
    /// Strength due today (day 0), runs on days 1, 3 and 5.
    private let strengthToday = LiveWeek(runDays: [1, 3, 5], strengthDays: [0, 2], longRunDay: 5, startsToday: true)

    @MainActor
    private func launchDue() -> XCUIApplication { launch() }

    /// Hoje offers today's session (day 0) and it can start: it is due on the real clock.
    @MainActor
    private func startTodaysSession(_ app: XCUIApplication, _ tag: String) {
        let start = app.buttons["today-start"]
        XCTAssertTrue(start.waitForExistence(timeout: 30), "Hoje offers today's session")
        XCTAssertTrue(start.isEnabled, "the plan's day 0 is due today (11b \"Hoje\")")
        XCTAssertFalse(el(app, "today-start-reason").exists)
        attach(app, "\(tag) — Hoje: o treino de hoje (plano começa hoje)")
        start.tap()
    }

    /// The one History row after a relaunch, opened: its detail and the athlete's voice.
    @MainActor
    private func openTheOnlyHistoryRow(_ app: XCUIApplication, _ tag: String) -> XCUIElement {
        let rows = historyRows(app)
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 30), "the engine's record holds the report after a relaunch")
        XCTAssertFalse(el(app, "history-empty").exists)
        XCTAssertEqual(rows.count, 1, "one report, one row: nothing else is invented")
        let row = rows.firstMatch
        attach(app, "\(tag) — histórico depois de reabrir: \(row.label)")
        row.tap()
        let detail = el(app, "history-detail")
        XCTAssertTrue(detail.waitForExistence(timeout: 10))
        return row
    }

    // MARK: #68

    /// #68 on a due day: the planned run of today recorded by the live recorder and reported with the athlete's own values (5 min, RPE 4)
    /// and the eligibility screen is recorded by the real engine ("Salvo"); after a relaunch on the same install History shows that run with
    /// the athlete's voice: 5 min, RPE 4.
    @MainActor
    func testDueRunIsRecordedByTheEngineAndShownInHistoryAfterARelaunch() {
        let app = launchDue()
        assertOnboarding(app, "68d — boas-vindas")
        enroll(app, "68d", week: runToday)
        startTodaysSession(app, "68d")
        XCTAssertTrue(el(app, "run-timer").waitForExistence(timeout: 10), "a recording of today's run started")
        attach(app, "68d — corrida de hoje gravando")
        reportPlannedRun(app, minutes: 5, rpe: 4)
        let reported = first(app, of: ["report-saved", "report-not-kept", "report-blocked", "report-screen-required"])
        attach(app, "68d — relato da corrida de hoje: \(reported ?? "sem resposta")")
        XCTAssertEqual(reported, "report-saved", "the engine records the report of a due run with its screen")
        tapScrolling(app, app.buttons["report-done"])
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 10))
        attach(app, "68d — Hoje depois do relato")

        let again = relaunch(app)
        XCTAssertFalse(el(again, "screen-report").waitForExistence(timeout: 3), "a saved report does not come back")
        let row = openTheOnlyHistoryRow(again, "68d")
        // Front C's History row reads the duration as m:ss ("Corrida leve, 11:34 · 5:00").
        XCTAssertTrue(row.label.contains("· 5:00"), "the row reads the athlete's 5 minutes: \(row.label)")
        let voice = el(again, "history-voice-ATHLETE")
        XCTAssertTrue(voice.waitForExistence(timeout: 10), "the athlete's voice is in the record")
        XCTAssertTrue(voice.label.contains("5 min"), voice.label)
        XCTAssertTrue(voice.label.contains("Esforço percebido (0 a 10): 4"), "the athlete's RPE 4: \(voice.label)")
        XCTAssertFalse(el(again, "history-voice-DEVICE").exists, "no device numbers: the simulator recorded no distance")
        attach(again, "68d — detalhe no histórico: voz do atleta, 5 min, esforço 4")
        closeSheet(again)
        eraseAccount(again, "68d")
        again.terminate()
    }

    // MARK: #37

    /// #37 on a due day: today's planned strength session logged in part (set 1 of the first exercise as prescribed, set 2 with 3 repetitions,
    /// every other set unstated, 30 min) with the eligibility screen is recorded by the real engine; after a relaunch History shows that
    /// session with only the two declared sets (none imputed).
    @MainActor
    func testDuePartialStrengthLogIsRecordedAndHistoryShowsOnlyTheDeclaredSets() {
        let app = launchDue()
        assertOnboarding(app, "37d — boas-vindas")
        enroll(app, "37d", week: strengthToday)
        startTodaysSession(app, "37d")
        _ = logStrengthInPart(app, "37d")
        let send = app.buttons["strength-save"]
        scrollToReach(app, send)
        XCTAssertFalse(send.isEnabled, "#68: no screen answered, nothing is sent")
        answerReportScreen(app)
        tapScrolling(app, send)
        let logged = first(app, of: ["strength-saved", "strength-not-kept", "strength-blocked", "strength-failed"])
        attach(app, "37d — registro de força de hoje: \(logged ?? "sem resposta")")
        XCTAssertEqual(logged, "strength-saved", "the engine records a partial log of a due session")
        closeSheet(app)
        backToTabs(app)

        let again = relaunch(app)
        let row = openTheOnlyHistoryRow(again, "37d")
        // The row of a partial log reads "Não feito" (completed = every prescribed set stated, CoachingCore `bindObservations`); the
        // athlete's minutes are in their voice, in the detail. Whether the row should say so is #186 (Histórico mostra "Não feito" para
        // força parcial); this journey asserts only what #37 requires.
        let voice = el(again, "history-voice-ATHLETE")
        XCTAssertTrue(voice.waitForExistence(timeout: 10), "the athlete's voice is in the record")
        XCTAssertTrue(voice.label.contains("30 min"), "the athlete's 30 min: \(voice.label)")
        // The sets line of each exercise: "reps[ × load]" per set, joined by " · ". Only the logged exercise has one, with its two sets.
        let detail = el(again, "history-detail")
        let lines = detail.staticTexts.allElementsBoundByIndex.map(\.label).filter { line in
            let parts = line.components(separatedBy: " · ")
            return !parts.isEmpty && parts.allSatisfy { $0.range(of: #"^\d+( × .+)?$"#, options: .regularExpression) != nil }
        }
        XCTAssertEqual(lines.count, 1, "one exercise logged, no set imputed elsewhere: \(lines)")
        let sets = lines.first?.components(separatedBy: " · ") ?? []
        XCTAssertEqual(sets.count, 2, "only the two declared sets: \(lines)")
        XCTAssertTrue(sets.last?.hasPrefix("3") ?? false, "set 2 as stated, 3 repetitions: \(sets)")
        attach(again, "37d — detalhe no histórico: só as 2 séries declaradas")
        closeSheet(again)
        eraseAccount(again, "37d")
        again.terminate()
    }

    // MARK: #99 (805:492)

    /// #99 / #72 on a due day: "Não estou 100%" with a red-flag sign ("dor no peito") and the screen reaches the real engine, whose
    /// clinical route is the safety state; Hoje shows the urgent hold (`805:492`): the urgent instruction as headline, the URGENTE card,
    /// "Entendi" first and the declaration after it, nothing to start. A relaunch keeps it. The readiness declaration then reaches the engine.
    @MainActor
    func testRedFlagOnADueDayShowsTheUrgentHoldAndReadinessReachesTheEngine() {
        let app = launchDue()
        assertOnboarding(app, "99 — boas-vindas")
        enroll(app, "99", week: runToday)
        XCTAssertTrue(app.buttons["today-start"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["today-start"].isEnabled, "today's run is due before the sign")
        openNotFeeling(app, "MILD_ILLNESS")
        let chest = app.buttons["sign-chestPainPressureOrTightness-yes"]
        XCTAssertTrue(chest.exists, "the engine asks the chest-pain sign")
        tapScrolling(app, chest)
        answerReportScreen(app)
        let send = app.buttons["nf-send"]
        scrollToReach(app, send)
        XCTAssertTrue(send.isEnabled, "a red flag waits for nothing but the screen")
        attach(app, "99 — sinal \"sim\" (dor no peito) e triagem")
        send.tap()
        let red = first(app, of: ["nf-blocked", "nf-kept", "nf-modified", "nf-needs-answers", "nf-held"])
        attach(app, "99 — sinal \"sim\": \(red ?? "sem resposta")")
        XCTAssertEqual(red, "nf-blocked", "the engine's clinical route is shown")
        closeSheet(app)
        assertUrgentHold(app, "99")

        let again = relaunch(app)
        assertUrgentHold(again, "99 — depois de reabrir")
        readiness(again, "99")
        eraseAccount(again, "99")
        again.terminate()
    }

    @MainActor
    private func assertUrgentHold(_ app: XCUIApplication, _ tag: String) {
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        let headline = el(app, "today-headline")
        XCTAssertTrue(headline.waitForExistence(timeout: 30))
        XCTAssertEqual(headline.label, "Pare agora e procure atendimento médico urgente", "the urgent instruction heads Hoje")
        let card = el(app, "guidance-urgent")
        XCTAssertTrue(card.exists, "the urgent card")
        XCTAssertTrue(card.label.localizedCaseInsensitiveContains("urgente"), card.label)
        let understood = app.buttons["hold-understood"], declare = app.buttons["hold-declare"]
        XCTAssertTrue(understood.exists && declare.exists)
        XCTAssertLessThan(understood.frame.minY, declare.frame.minY, "\"Entendi\" first, the declaration after it")
        XCTAssertFalse(app.buttons["today-start"].exists, "nothing starts under the hold")
        attach(app, "\(tag) — Hoje urgente (805:492): Entendi e Declarar")
        for _ in 0..<4 { app.swipeDown() }
        attach(app, "\(tag) — Hoje urgente (805:492): manchete e cartão URGENTE")
    }

    // MARK: #102 / #122

    /// #102 / #122 on a 12-week plan that starts today: Hoje's race card with the phase track (#122: the phase names of a 12-week plan),
    /// then Plano (week 1, today's sessions) and the detail of a run and of a strength session, as the real engine planned them.
    @MainActor
    func testPlanSessionDetailsAndTheRaceCardOnATwelveWeekPlan() {
        let app = launchDue()
        assertOnboarding(app, "102 — boas-vindas")
        var week = runToday
        week.raceDaysAhead = 70
        enroll(app, "102", week: week)
        let race = el(app, "today-race")
        XCTAssertTrue(race.waitForExistence(timeout: 30), "Hoje has the race card")
        XCTAssertTrue(scrollClearOfTabBar(app, race), "the race card clears the tab bar")
        XCTAssertTrue(race.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "semana 1 de 12")).firstMatch.exists, "#122: the race card reads week 1 of the 12-week plan")
        attach(app, "122 — Hoje: cartão da Prova, plano de 12 semanas")

        backToTabs(app)
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "screen-plan").waitForExistence(timeout: 10))
        let sessions = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan-session-'"))
        XCTAssertTrue(sessions.firstMatch.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(sessions.count, 5, "week 1: three runs and two strength sessions")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan-session-' AND identifier CONTAINS '-run-d0'")).firstMatch.exists,
                      "today's run is the plan's day 0")
        let title = el(app, "plan-week-title")
        XCTAssertTrue(title.exists && title.label.contains("Semana 1 de 12"), "Plano opens on week 1 of 12: \(title.label)")
        attach(app, "102 — Plano: semana 1")
        for _ in 0..<3 { app.swipeUp() }
        attach(app, "102 — Plano: semana 1, resto da semana")

        let run = openPlannedSession(app, sport: "run", day: 0)
        XCTAssertTrue(el(app, "session-steps").waitForExistence(timeout: 10) || el(app, "session-chart").exists, "the run's structure")
        attach(app, "102 — detalhe da corrida \(run)")
        let strength = openPlannedSession(app, sport: "str")
        XCTAssertTrue(el(app, "session-exercises").waitForExistence(timeout: 10), "the strength session's exercises")
        attach(app, "102 — detalhe da força \(strength)")
        eraseAccount(app, "102")
        app.terminate()
    }
}
