import XCTest

/// The live composition's shared UI-test steps (#16, #83, #18): launched WITHOUT `-scenario`, the app opens the real CoachingHost (A),
/// HealthKitIngestor (B) and RunRecorder (C). Synthetic answers only (the engine runs in its synthetic shadow mode).
///
/// #83: every test is its own install. `-isolatedLiveStores <token>` (Debug) puts the identity, A's store, B's queue and C's recordings in a
/// folder of that token and A's Keychain items under a service of their own. The token is new in `setUp`, kept across the relaunches of one
/// test (the same install, so a relaunch reads what the previous process recorded), and changed on purpose to stand for a reinstall.
///
/// Every live test enrols through `answerOnboarding` / `enroll` and leaves through `eraseAccount`: when the onboarding changes, only these
/// steps change.
class LiveTestCase: XCTestCase {
    /// The install this test runs in (`-isolatedLiveStores`).
    var install = ""

    override func setUp() {
        continueAfterFailure = false
        install = UUID().uuidString
    }

    @MainActor
    func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // `-simulatedLocation` (Debug): scripted location in the live composition, so a run records with no permission prompt (#63 P3-6).
        app.launchArguments = extra + ["-isolatedLiveStores", install, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor
    func tapScrolling(_ app: XCUIApplication, _ e: XCUIElement) {
        var tries = 0
        while !e.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        e.tap()
    }

    /// Waits for `ob-next` to exist and be enabled, taps it, then waits for the next step's own element (as OnboardingTests).
    @MainActor
    func tapNext(_ app: XCUIApplication, expecting next: XCUIElement?, _ step: String) {
        let button = app.buttons["ob-next"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isEnabled == true"), object: button)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed, "ob-next enabled before \(step)")
        button.tap()
        if let next { XCTAssertTrue(next.waitForExistence(timeout: 10), "reached \(step)") }
    }

    /// #61: the step cannot be left before the athlete's own choice: `ob-next` is off and the step says what is missing.
    @MainActor
    func assertChoiceRequired(_ app: XCUIApplication, _ step: String) {
        XCTAssertTrue(app.buttons["ob-next"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["ob-next"].isEnabled, "\(step): no default, the athlete chooses")
        XCTAssertTrue(el(app, "ob-required").exists, "\(step): the step says what is missing")
    }

    /// Picks the 15th of the month `monthsAhead` months from now in the race-date calendar and confirms (as OnboardingTests).
    @MainActor
    func chooseRaceDate(_ app: XCUIApplication, monthsAhead: Int = 1) {
        tapScrolling(app, app.buttons["ob-event-date"])
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        let header = picker.buttons["DatePicker.Show"].staticTexts.firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 10))
        for _ in 0..<monthsAhead {
            let shown = header.label
            picker.buttons["DatePicker.NextMonth"].tap()
            let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", shown), object: header)
            XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 10), .completed, "the calendar shows the next month")
        }
        let day = picker.buttons.matching(NSPredicate(format: "label CONTAINS ', 15 de ' AND enabled == true")).firstMatch
        XCTAssertTrue(day.waitForExistence(timeout: 10))
        day.tap()
        let confirm = app.buttons["ob-event-date-confirm"]
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: confirm)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 10), .completed)
        confirm.tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 10), "the calendar closed")
    }

    /// NOT_ENROLLED from the real host: onboarding, never the fixture "Hoje", never the operational error, no crash.
    @MainActor
    func assertOnboarding(_ app: XCUIApplication, _ name: String) {
        XCTAssertTrue(el(app, "screen-onboarding").waitForExistence(timeout: 60), "the real host answers NOT_ENROLLED → onboarding")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        XCTAssertFalse(app.buttons["tab-today"].exists)
        XCTAssertEqual(app.state, .runningForeground)
        attach(app, name)
    }

    /// The real onboarding with synthetic answers, up to and including the last "Continuar" (the one write to the real engine).
    /// #61: the race date and the plan length are the athlete's choices (no default): a 10K on the 15th `raceMonthsAhead` months from now
    /// inside a plan of `weeks` weeks. `requireChoices` also asserts, before each choice, that the step cannot be left without it.
    @MainActor
    func answerOnboarding(_ app: XCUIApplication, raceMonthsAhead: Int = 1, weeks: Int = 12, requireChoices: Bool = false) {
        let age = app.textFields["ob-age"]
        tapNext(app, expecting: age, "age")
        age.tap(); age.typeText("32")
        tapNext(app, expecting: app.buttons["ob-event-date"], "goals")
        if requireChoices {
            assertChoiceRequired(app, "race date")
            attach(app, "live — objetivo sem data da prova: não continua (#61)")
        }
        chooseRaceDate(app, monthsAhead: raceMonthsAhead)
        tapNext(app, expecting: app.staticTexts["Sua experiência"], "experience")
        tapNext(app, expecting: app.staticTexts["Sua semana"], "schedule")
        if requireChoices {
            assertChoiceRequired(app, "plan length")
            attach(app, "live — semana sem duração do plano: não continua (#61)")
        }
        tapScrolling(app, app.buttons["chip-\(weeks)"])
        tapNext(app, expecting: app.staticTexts["O que você tem para treinar força?"], "equipment")
        tapNext(app, expecting: el(app, "ob-anchor-toggle"), "anchor")
        tapNext(app, expecting: app.staticTexts["Cuidados"], "care")
        app.buttons["ob-care.none"].tap()
        for k in ["pain", "persistentPain", "injury", "illness", "functionalLimitation", "clinicalConcern"] { tapScrolling(app, app.buttons["eligibility-\(k)-no"]) }
        let confirm = app.switches["eligibility-confirm"]
        var tries = 0
        while !confirm.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        confirm.switches.firstMatch.exists ? confirm.switches.firstMatch.tap() : confirm.tap()
        XCTAssertTrue(app.buttons["ob-next"].isEnabled)
        app.buttons["ob-next"].tap()
        for p in ["COACHING", "HEALTH_SIGNALS", "LEARNING"] { tapScrolling(app, app.buttons["consent-\(p)-yes"]) }
        app.buttons["ob-next"].tap()
    }

    /// Real onboarding with synthetic answers until the real engine built the plan and Hoje reads it from the same host.
    @MainActor
    func enroll(_ app: XCUIApplication, _ label: String) {
        answerOnboarding(app)
        XCTAssertTrue(el(app, "ob-created").waitForExistence(timeout: 60), "the real engine created the plan (\(label))")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        attach(app, "live — plano criado pelo motor real (\(label))")
        app.buttons["ob-open"].tap()
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 30))
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 10))
        XCTAssertFalse(el(app, "state-operational-error").exists)
        attach(app, "live — Hoje depois do cadastro real (\(label))")
    }

    /// Profile → erase the account (G07 through A, B purged by A, C's recordings by the shell) → the erased state.
    @MainActor
    func eraseAccount(_ app: XCUIApplication, _ label: String) {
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

    /// The first element of `ids` that appears within `timeout`, else nil.
    @MainActor
    func first(_ app: XCUIApplication, of ids: [String], timeout: TimeInterval = 30) -> String? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if let hit = ids.first(where: { el(app, $0).exists }) { return hit }
            _ = el(app, ids[0]).waitForExistence(timeout: 0.5)
        } while Date() < deadline
        return nil
    }

    /// A planned session of the current plan week on the Plan tab (`-run-` or `-str-` in the engine's session id).
    @MainActor
    func openPlannedSession(_ app: XCUIApplication, sport: String) -> String {
        backToTabs(app)
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "screen-plan").waitForExistence(timeout: 10))
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan-session-' AND identifier CONTAINS %@", "-\(sport)-")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the real plan has a \(sport) session this week")
        let id = String(row.identifier.dropFirst("plan-session-".count))
        tapScrolling(app, row)
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        return id
    }

    /// Back from a pushed screen (a session, the profile) to the tab bar, which only the root of a tab shows.
    @MainActor
    func backToTabs(_ app: XCUIApplication) {
        var tries = 0
        while !app.buttons["tab-today"].exists && app.navigationBars.buttons.firstMatch.exists && tries < 4 {
            app.navigationBars.buttons.firstMatch.tap(); tries += 1
            _ = app.buttons["tab-today"].waitForExistence(timeout: 2)
        }
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 10), "back at the tab bar")
    }

    @MainActor
    func closeSheet(_ app: XCUIApplication) {
        app.buttons["Fechar"].firstMatch.tap()
    }
}
