import XCTest

/// The live composition (#16): launched WITHOUT `-scenario`, the app opens the real CoachingHost (A) and HealthKitIngestor (B) and the
/// RunRecorder (C). Synthetic data only (the engine runs in its synthetic shadow mode).
///
/// #83: every test is its own install. `-isolatedLiveStores <token>` (Debug) puts the identity, A's store, B's queue and C's recordings in a
/// folder of that token and A's Keychain items under a service of their own, so a test never depends on what an earlier test or run left
/// (an athlete enrolled by a run that failed half way) and never reads or touches the app's standard stores or Keychain items. The token is
/// new in `setUp`, kept across the relaunches of one test (the same install), and changed on purpose to stand for a reinstall.
final class LiveCompositionTests: XCTestCase {
    /// The install this test runs in (`-isolatedLiveStores`).
    private var install = ""

    override func setUp() {
        continueAfterFailure = false
        install = UUID().uuidString
    }

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // `-simulatedLocation` (Debug): scripted location in the live composition, so a run records with no permission prompt (#63 P3-6).
        app.launchArguments = extra + ["-isolatedLiveStores", install, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor
    private func tapScrolling(_ app: XCUIApplication, _ e: XCUIElement) {
        var tries = 0
        while !e.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        e.tap()
    }

    /// Waits for the step's button (`ob-next` unless named) to exist and be enabled, taps it, then waits for the next step's own element.
    @MainActor
    private func tapNext(_ app: XCUIApplication, expecting next: XCUIElement?, _ step: String, button id: String = "ob-next") {
        let button = app.buttons[id]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isEnabled == true"), object: button)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed, "\(id) enabled before \(step)")
        button.tap()
        if let next { XCTAssertTrue(next.waitForExistence(timeout: 10), "reached \(step)") }
    }

    /// Turns one column of the onboarding's "Seletor em roda" (04, 18; #101) the way a finger does: a slow drag of whole rows (36 pt) with a
    /// hold, so the column snaps with no fling, then reads the value the column announces and corrects. `row` maps that value to its row
    /// ("—", the unanswered first row, is 0).
    @MainActor
    private func turnWheel(_ app: XCUIApplication, _ id: String, to target: Int, row: (String) -> Int?) {
        let column = el(app, id)
        XCTAssertTrue(column.waitForExistence(timeout: 10), id)
        for _ in 0..<40 {
            let value = column.value as? String ?? "—"
            guard let current = value == "—" ? 0 : row(value) else { return XCTFail("\(id): unreadable value \(value)") }
            if current == target { return }
            let rows = max(-4, min(4, target - current))
            let from = column.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -36 * CGFloat(rows))), withVelocity: .slow,
                       thenHoldForDuration: 0.4)
        }
        XCTFail("\(id) did not reach row \(target): \(String(describing: column.value))")
    }

    /// Taps the "+" of an onboarding counter row (its 44 pt button at the row's right end; the row is one adjustable element) `times` times,
    /// then the row announces `value` (e.g. "30 min").
    @MainActor
    private func count(_ app: XCUIApplication, _ id: String, times: Int, reads value: String) {
        let row = el(app, id)
        XCTAssertTrue(row.waitForExistence(timeout: 10), id)
        var tries = 0
        while !row.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        let plus = row.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(CGVector(dx: row.frame.width - 22, dy: 0))
        for _ in 0..<times { plus.tap() }
        XCTAssertEqual(row.value as? String, value, id)
    }

    /// 04 (#101): the race day on the day / month / year wheel — the 5th of the month 8 weeks from today, so it is always at least 7 days
    /// after the plan's start (next Monday) and inside 16 weeks (D04 A, `838:3864`); 04 then reads the plan's weeks to that day.
    @MainActor
    private func chooseRaceDate(_ app: XCUIApplication) {
        let calendar = Calendar(identifier: .gregorian), now = Date()
        let target = calendar.date(byAdding: .day, value: 56, to: now)!
        let month = calendar.component(.month, from: target), year = calendar.component(.year, from: target)
        let startYear = calendar.component(.year, from: now)
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR")
        let months = f.shortMonthSymbols.map { $0.replacingOccurrences(of: ".", with: "").lowercased(with: f.locale) }
        turnWheel(app, "ob-race-day", to: 5, row: { Int($0) })
        turnWheel(app, "ob-race-month", to: month, row: { v in months.firstIndex(of: v).map { $0 + 1 } })
        turnWheel(app, "ob-race-year", to: year - startYear + 1, row: { Int($0).map { $0 - startYear + 1 } })
        XCTAssertTrue(el(app, "ob-race-reading").waitForExistence(timeout: 10), "04 reads the plan's weeks to the race day")
        XCTAssertFalse(el(app, "ob-race-beyond").exists)
    }

    /// NOT_ENROLLED from the real host: onboarding, never the fixture "Hoje", never the operational error, no crash.
    @MainActor
    private func assertOnboarding(_ app: XCUIApplication, _ name: String) {
        XCTAssertTrue(el(app, "screen-onboarding").waitForExistence(timeout: 60), "the real host answers NOT_ENROLLED → onboarding")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        XCTAssertFalse(app.buttons["tab-today"].exists)
        XCTAssertEqual(app.state, .runningForeground)
        attach(app, name)
    }

    @MainActor
    func testAFreshLaunchShowsOnboardingFromTheRealHost() {
        let app = launch()
        assertOnboarding(app, "live — primeira abertura (NOT_ENROLLED)")
    }

    /// The real onboarding (Figma 10, #101) with synthetic answers, every screen tapped as an athlete does (no `-onboardingSeed`: that is the
    /// fixture composition's), until the real engine built the plan (31 reads it), then 32 → 33 → 34 → Hoje, which reads it from the same
    /// host. Synthetic athlete: hybrid, a 10K on the 5th of the month 8 weeks from today, runs Tue/Thu/Sat (long run Sat, mornings), strength
    /// Wed/Fri (nights; 0 is Monday), 32 years, 3 run days / 90 min / longest 40 min in the last 4 weeks, 6 months–2 years of both, no result, no care item.
    /// Each step is attached (`live · onboarding · <step> (<label>)`).
    @MainActor
    private func enroll(_ app: XCUIApplication, _ label: String) {
        func shot(_ step: String) { attach(app, "live · onboarding · \(step) (\(label))") }
        func title(_ text: String) -> XCUIElement { app.staticTexts[text] }
        XCTAssertTrue(app.buttons["ob-start"].waitForExistence(timeout: 10), "01 Abertura")
        shot("01 Abertura")
        app.buttons["ob-start"].tap()
        // Etapa 1 · Objetivo
        XCTAssertTrue(title("O que você quer treinar?").waitForExistence(timeout: 10), "02")
        el(app, "ob-train-both").tap()
        shot("02 O que treinar")
        tapNext(app, expecting: title("O que você busca na corrida?"), "03")
        app.buttons["ob-pill-10K"].tap()
        shot("03 Objetivo na corrida")
        tapNext(app, expecting: title("Quando é a prova?"), "04")
        chooseRaceDate(app)
        shot("04 Data da prova")
        tapNext(app, expecting: title("Tem um tempo em mente?"), "05")
        shot("05 Meta de tempo")
        tapNext(app, expecting: title("E na força?"), "06", button: "ob-skip")   // "Seguir sem meta"
        app.buttons["ob-pill-GENERAL"].tap()
        shot("06 Objetivo na força")
        tapNext(app, expecting: title("Objetivo · etapa 1 de 4 concluída"), "08")
        shot("08 Respiro objetivo")
        // Etapa 2 · Rotina
        tapNext(app, expecting: title("Em quais dias você treina?"), "09")
        for d in [1, 3, 5] { tapScrolling(app, app.buttons["ob-day-run-\(d)"]) }
        for d in [2, 4] { tapScrolling(app, app.buttons["ob-day-strength-\(d)"]) }
        tapScrolling(app, app.buttons["ob-turn-run-morning"])
        tapScrolling(app, app.buttons["ob-turn-strength-night"])
        shot("09 Sua semana")
        tapNext(app, expecting: title("Qual é o dia da corrida mais longa?"), "10")
        tapScrolling(app, app.buttons["ob-pill-5"])
        shot("10 Dia do longão")
        tapNext(app, expecting: title("Quanto tempo cabe em cada treino?"), "11")
        count(app, "ob-duration-run", times: 5, reads: "30 min")
        count(app, "ob-duration-long", times: 11, reads: "60 min")
        count(app, "ob-duration-strength", times: 8, reads: "45 min")
        shot("11 Duração")
        tapNext(app, expecting: title("Onde você treina força?"), "12")
        app.buttons["ob-pill-fullGym"].tap()
        shot("12 Onde treina força")
        tapNext(app, expecting: title("Onde você corre?"), "13")
        app.buttons["ob-pill-street"].tap()
        shot("13 Onde corre")
        tapNext(app, expecting: title("Na corrida, você usa"), "14")
        app.buttons["ob-pill-iPhoneOnly"].tap()
        shot("14 O que usa na corrida")
        tapNext(app, expecting: title("Rotina · etapa 2 de 4 concluída"), "16")
        shot("16 Respiro rotina")
        // Etapa 3 · Você
        tapNext(app, expecting: title("Como podemos te chamar?"), "17")
        shot("17 Nome (opcional, em branco)")
        tapNext(app, expecting: title("Qual é a sua idade?"), "18")
        turnWheel(app, "ob-age", to: 32 - 9, row: { Int($0).map { $0 - 9 } })
        shot("18 Idade")
        tapNext(app, expecting: title("Altura e peso"), "19")
        shot("19 Altura e peso")
        tapNext(app, expecting: title("Quer usar seus dados do Apple Saúde?"), "20", button: "ob-skip")   // "Pular"
        XCTAssertFalse(app.buttons["ob-health-connect"].isEnabled, "D15: no Apple Health port behind it")
        shot("20 Apple Saúde")
        tapNext(app, expecting: title("Como está a sua corrida hoje?"), "21", button: "ob-skip")   // "Agora não"
        count(app, "ob-run-days", times: 4, reads: "3 dias")
        count(app, "ob-run-minutes", times: 10, reads: "90 min")
        count(app, "ob-run-longest", times: 9, reads: "40 min")
        shot("21 Corrida hoje")
        tapNext(app, expecting: title("Há quanto tempo você corre com regularidade?"), "22")
        app.buttons["ob-pill-sixMonthsToTwoYears"].tap()
        shot("22 Tempo de corrida")
        tapNext(app, expecting: title("Tem um resultado recente?"), "23")
        app.buttons["ob-skip"].tap()   // "Não tenho resultado recente" (the variant, then Continuar)
        shot("23 Sem resultado recente")
        tapNext(app, expecting: title("Há quanto tempo você treina força?"), "25")
        app.buttons["ob-pill-sixMonthsToTwoYears"].tap()
        count(app, "ob-strength-days", times: 3, reads: "2 dias")
        shot("25 Força até aqui")
        tapNext(app, expecting: title("Algum destes vale para você hoje?"), "27")
        tapScrolling(app, app.buttons["ob-care-none"])
        shot("27 Cuidados")
        tapNext(app, expecting: title("Você · etapa 3 de 4 concluída"), "28")
        shot("28 Respiro você")
        // Etapa 4 · Seus dados → the real engine
        tapNext(app, expecting: title("Como seus dados são usados"), "29")
        for p in ["HEALTH_SIGNALS", "LEARNING"] { tapScrolling(app, app.switches["ob-consent-\(p)"]) }
        shot("29 Seus dados")
        tapNext(app, expecting: nil, "31", button: "ob-build")

        XCTAssertTrue(el(app, "ob-ready").waitForExistence(timeout: 60), "the real engine created the plan (\(label))")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        XCTAssertFalse(el(app, "ob-not-built").exists)
        attach(app, "live — plano criado pelo motor real (\(label))")
        shot("31 Plano pronto")
        app.buttons["ob-save"].tap()
        XCTAssertTrue(app.buttons["ob-continue-here"].waitForExistence(timeout: 10), "32 Salvar o plano")
        XCTAssertFalse(app.buttons["ob-account-apple"].isEnabled, "no account behind it (D18)")
        shot("32 Salvar o plano")
        app.buttons["ob-continue-here"].tap()
        XCTAssertTrue(app.buttons["ob-test-continue"].waitForExistence(timeout: 10), "33 build de teste")
        shot("33 Assinatura (teste)")
        app.buttons["ob-test-continue"].tap()
        XCTAssertTrue(app.buttons["ob-go-today"].waitForExistence(timeout: 10), "34 Primeira semana")
        shot("34 Primeira semana")
        app.buttons["ob-go-today"].tap()
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 30))
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        XCTAssertFalse(el(app, "state-operational-error").exists)
        attach(app, "live — Hoje depois do cadastro real (\(label))")
    }

    /// An unplanned run recorded by the live composition's recorder into the REAL `RecordingStore` (scripted location, `-simulatedLocation`),
    /// finished and reported to the real host. Before week 1 the real engine answers that it was not kept as a separate session, so the report
    /// stays open (resendable); the process is killed there and the finished recording comes back from the real store at the next launch.
    /// Leaving without saving then discards it (C's own discard). Returns the relaunched app.
    @MainActor
    private func recordARun(_ app: XCUIApplication) -> XCUIApplication {
        app.buttons["tab-add"].tap()
        XCTAssertTrue(app.buttons["add-run-now"].waitForExistence(timeout: 10))
        app.buttons["add-run-now"].tap()
        XCTAssertTrue(el(app, "run-timer").waitForExistence(timeout: 10), "a recording started")
        app.buttons["run-pause"].tap()
        XCTAssertTrue(app.staticTexts["Pausado"].waitForExistence(timeout: 5))
        app.buttons["run-finish"].tap()
        app.buttons["run-finish-confirm"].firstMatch.tap()
        XCTAssertTrue(el(app, "screen-report").waitForExistence(timeout: 10))
        tapScrolling(app, app.buttons["report-unusual-no"])
        // #68: the report carries a current eligibility screen (the real engine records no athlete report without one).
        answerReportScreen(app)
        tapScrolling(app, app.buttons["report-save"])
        let saved = el(app, "report-saved"), notKept = el(app, "report-not-kept")
        var waited = 0
        while !saved.exists && !notKept.exists && waited < 30 { _ = notKept.waitForExistence(timeout: 1); waited += 1 }
        XCTAssertTrue(saved.exists || notKept.exists, "the real host answered the report")
        attach(app, "live — corrida gravada e relatada")
        if saved.exists {
            tapScrolling(app, app.buttons["report-done"])
            XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 10))
            return app
        }
        app.terminate()
        let again = launch()
        XCTAssertTrue(el(again, "screen-report").waitForExistence(timeout: 60), "the finished recording came back from the real store")
        XCTAssertFalse(el(again, "state-operational-error").exists)
        attach(again, "live — gravação de volta depois de matar o processo")
        tapScrolling(again, again.buttons["report-leave"])
        // The dialog's own button (the report's button has the same label).
        let leave = again.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Sair sem salvar", "report-leave")).firstMatch
        XCTAssertTrue(leave.waitForExistence(timeout: 10))
        leave.tap()
        XCTAssertTrue(el(again, "screen-report").waitForNonExistence(timeout: 10), "the report closed")
        XCTAssertTrue(again.buttons["tab-today"].waitForExistence(timeout: 10))
        return again
    }

    /// Profile → erase the account (G07 through A, B purged by A, C's recordings by the shell) → the erased state.
    @MainActor
    private func eraseAccount(_ app: XCUIApplication, _ label: String) {
        app.buttons["open-profile"].tap()
        let erase = app.buttons["profile-erase-account"]
        XCTAssertTrue(erase.waitForExistence(timeout: 10))
        var tries = 0
        while !erase.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        erase.tap()
        app.buttons["profile-erase-confirm"].firstMatch.tap()
        XCTAssertTrue(el(app, "state-gone").waitForExistence(timeout: 30))
        attach(app, "live — conta apagada (\(label))")
    }

    /// #76: a damaged identity file shows its own state, with no "try again", through the live composition's real failure path
    /// (`AthleteIdentityStore.Failure.malformed` → `ACCOUNT_IDENTITY_DAMAGED`). `-simulateDamagedIdentity` (Debug) points the composition at a
    /// damaged file written for this launch in the temporary folder; the real identity file is neither read nor touched, so nothing of this
    /// test stays on the simulator.
    @MainActor
    func testADamagedIdentityShowsItsOwnStateWithNoRetry() {
        let app = launch(["-simulateDamagedIdentity"])
        XCTAssertTrue(el(app, "state-identity-damaged").waitForExistence(timeout: 30), "the damaged-identity state")
        XCTAssertTrue(app.staticTexts["Não conseguimos abrir sua conta neste aparelho"].exists)
        XCTAssertFalse(el(app, "state-retry").exists, "no try again: opening again reads the same file")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        XCTAssertFalse(app.buttons["tab-today"].exists)
        attach(app, "live — identidade danificada, sem tentar de novo")
        // Still that state a moment later (nothing re-opens it into another state).
        XCTAssertFalse(el(app, "state-retry").waitForExistence(timeout: 3))
        XCTAssertTrue(el(app, "state-identity-damaged").exists)
        app.terminate()
    }

    /// A's first-launch reconciliation for this launch, from the Debug marker an isolated launch shows (`debug-host-reconciliation`):
    /// `<outcome> leftovers=<A's items in the Keychain before it opened> remaining=<of those, still there with the same bytes after>`.
    @MainActor
    private func reconciliation(_ app: XCUIApplication) -> (outcome: String, leftovers: Int, remaining: Int) {
        let probe = app.staticTexts["debug-host-reconciliation"]
        XCTAssertTrue(probe.waitForExistence(timeout: 30), "the Debug reconciliation marker")
        let parts = probe.label.split(separator: " ").map(String.init)
        func value(_ key: String) -> Int { parts.first { $0.hasPrefix(key + "=") }.flatMap { Int($0.dropFirst(key.count + 1)) } ?? -1 }
        return (parts.first ?? "", value("leftovers"), value("remaining"))
    }

    /// #49 through the live composition, as after a reinstall: the app's container goes, its Keychain items stay. The first install enrols
    /// (A's record, and its integrity key and the athlete's anchor in the Keychain); a relaunch of that install reconciles nothing and opens
    /// on Hoje. The next launch is a new install (a new token: no identity, no record, no install marker) over the same Keychain service:
    /// A's first-launch reconciliation reports `FRESH_INSTALL_PURGED`, found the first install's items (leftovers > 0) and none of them is
    /// still there once A has opened (remaining = 0). The athlete meets onboarding, never an error, and the real engine accepts a new
    /// enrolment. What it does not prove: that a leftover would have harmed the new account (its anchors are per athlete, never read by a
    /// new id); it proves the cleanup itself, which a broken removal fails.
    @MainActor
    func testAReinstallRemovesThePreviousInstallsKeychainItemsAndStartsANewAccount() {
        let first = launch()
        assertOnboarding(first, "live — primeira instalação")
        XCTAssertEqual(reconciliation(first).outcome, "FRESH_INSTALL_PURGED", "a new install reconciles")
        enroll(first, "primeira instalação")
        first.terminate()

        let relaunched = launch()
        XCTAssertTrue(relaunched.buttons["tab-today"].waitForExistence(timeout: 60), "the same install keeps its athlete")
        XCTAssertFalse(el(relaunched, "state-operational-error").exists)
        let same = reconciliation(relaunched)
        XCTAssertEqual(same.outcome, "NOT_NEEDED", "a relaunch of the same install reconciles nothing")
        XCTAssertGreaterThan(same.leftovers, 0, "the enrolled install has its items in the Keychain")
        relaunched.terminate()

        install = UUID().uuidString
        let reinstalled = launch()
        assertOnboarding(reinstalled, "live — reinstalação, Keychain mantido")
        let r = reconciliation(reinstalled)
        XCTAssertEqual(r.outcome, "FRESH_INSTALL_PURGED", "the reinstall reconciles")
        XCTAssertGreaterThan(r.leftovers, 0, "the first install's Keychain items were still there before A opened")
        XCTAssertEqual(r.remaining, 0, "none of them is left once A has opened")
        attach(reinstalled, "live — reinstalação: \(r.outcome) leftovers=\(r.leftovers) remaining=\(r.remaining)")
        enroll(reinstalled, "depois da reinstalação")
        reinstalled.terminate()
    }

    /// The first real journey (#17) and the erasure end to end (#63 P3-6), synthetic answers: the real engine builds the plan, a run is
    /// recorded by the live recorder into the real recordings store (see `recordARun`: before week 1 the report is not kept, so the recording
    /// ends discarded by C itself; the G07 erasure of C's store with a recording still in it is proven by `PendingErasureTests`, not here),
    /// the account is erased. The next launch is a new athlete id (CCP-A-05) and starts at onboarding; the composition's pending erasure
    /// runs and checks C's index before it opens (#63 P3-1). Then the athlete enrols AGAIN on the same install: the real host accepts the
    /// new id (A's purge of the erased account is done; no ANOTHER_ATHLETE_ON_THIS_INSTALL), and Hoje opens with nothing of a recording.
    /// The second account is erased too, so the install ends as it started (no record).
    @MainActor
    func testRealOnboardingCreatesAPlanThenEraseMakesTheNextLaunchANewAccount() {
        let app = launch()
        assertOnboarding(app, "live — boas-vindas")
        enroll(app, "primeira conta")
        let afterRun = recordARun(app)
        eraseAccount(afterRun, "primeira conta")
        afterRun.terminate()

        let again = launch()
        assertOnboarding(again, "live — nova conta depois da exclusão")
        enroll(again, "nova conta no mesmo aparelho")
        // Nothing of a recording comes back on Hoje (the shell restores one on appear): absent for a while, not just at one instant.
        XCTAssertFalse(el(again, "screen-report").waitForExistence(timeout: 5), "no report of a recording comes back")
        XCTAssertFalse(el(again, "run-timer").exists, "no recording comes back")
        eraseAccount(again, "nova conta")
        again.terminate()

        let last = launch()
        assertOnboarding(last, "live — terceira abertura, sem registro")
    }
}
