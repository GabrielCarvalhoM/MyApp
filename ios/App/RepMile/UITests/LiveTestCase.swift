import XCTest

/// The live composition's shared UI-test steps (#16, #83, #18): launched WITHOUT `-scenario`, the app opens the real CoachingHost (A),
/// HealthKitIngestor (B) and RunRecorder (C). Synthetic answers only (the engine runs in its synthetic shadow mode).
///
/// #83: every test is its own install. `-isolatedLiveStores <token>` (Debug) puts the identity, A's store, B's queue and C's recordings in a
/// folder of that token and A's Keychain items under a service of their own, so a test never depends on what an earlier test or run left
/// and never reads or touches the app's standard stores or Keychain items. The token is new in `setUp`, kept across the relaunches of one
/// test (the same install, so a relaunch reads what the previous process recorded), and changed on purpose to stand for a reinstall.
///
/// Every live test enrols through `enroll` (`LiveOnboardingDriver.swift`, the real onboarding tapped screen by screen) and leaves through
/// `eraseAccount`: when the onboarding changes, only the driver changes.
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

    /// NOT_ENROLLED from the real host: onboarding, never the fixture "Hoje", never the operational error, no crash.
    @MainActor
    func assertOnboarding(_ app: XCUIApplication, _ name: String) {
        XCTAssertTrue(el(app, "screen-onboarding").waitForExistence(timeout: 60), "the real host answers NOT_ENROLLED → onboarding")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        XCTAssertFalse(app.buttons["tab-today"].exists)
        XCTAssertEqual(app.state, .runningForeground)
        attach(app, name)
    }

    /// Profile → Dados e privacidade → erase the account (G07 through A, B purged by A, C's recordings by the shell) → the erased state.
    @MainActor
    func eraseAccount(_ app: XCUIApplication, _ label: String) {
        backToTabs(app)
        if !app.buttons["open-profile"].exists { app.buttons["tab-today"].tap() }
        XCTAssertTrue(app.buttons["open-profile"].waitForExistence(timeout: 10))
        app.buttons["open-profile"].tap()
        // #163 B5 (front C): "Apagar conta" lives in Perfil → Dados e privacidade.
        let row = app.buttons["profile-data-privacy"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        var rowTries = 0
        while !row.isHittable && rowTries < 8 { app.swipeUp(); rowTries += 1 }
        row.tap()
        XCTAssertTrue(el(app, "screen-data-privacy").waitForExistence(timeout: 10))
        let erase = app.buttons["profile-erase-account"]
        XCTAssertTrue(erase.waitForExistence(timeout: 10))
        var tries = 0
        while !erase.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        erase.tap()
        app.buttons["profile-erase-confirm"].firstMatch.tap()
        XCTAssertTrue(el(app, "state-gone").waitForExistence(timeout: 30))
        attach(app, "live — conta apagada (\(label))")
    }

    /// The same install, a new process: terminate, launch with the same token and wait for the tab bar (the athlete is kept).
    @MainActor
    func relaunch(_ app: XCUIApplication, _ extra: [String] = []) -> XCUIApplication {
        app.terminate()
        let again = launch(extra)
        XCTAssertTrue(again.buttons["tab-today"].waitForExistence(timeout: 60), "the same install keeps its athlete")
        XCTAssertFalse(el(again, "state-operational-error").exists)
        return again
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

    /// A planned session of the shown plan week on the Plan tab (`-run-` or `-str-` in the engine's session id; `day`: that day only).
    @MainActor
    func openPlannedSession(_ app: XCUIApplication, sport: String, day: Int? = nil) -> String {
        backToTabs(app)
        app.buttons["tab-plan"].tap()
        XCTAssertTrue(el(app, "screen-plan").waitForExistence(timeout: 10))
        let suffix = day.map { "-\(sport)-d\($0)" } ?? "-\(sport)-"
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan-session-' AND identifier CONTAINS %@", suffix)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the real plan has a \(sport) session this week (\(suffix))")
        let id = String(row.identifier.dropFirst("plan-session-".count))
        tapScrolling(app, row)
        XCTAssertTrue(el(app, "screen-session").waitForExistence(timeout: 10))
        return id
    }

    /// Back from a pushed screen (a session, the profile) to the tab bar, which only the root of a tab shows.
    @MainActor
    func backToTabs(_ app: XCUIApplication) {
        var tries = 0
        // Front C's Perfil and Dados e privacidade hide the navigation bar: their own controls (`privacy-back`, `profile-close`) lead back.
        func back() -> XCUIElement? {
            for id in ["privacy-back", "profile-close"] where app.buttons[id].exists { return app.buttons[id] }
            return app.navigationBars.buttons.firstMatch.exists ? app.navigationBars.buttons.firstMatch : nil
        }
        while !app.buttons["tab-today"].isHittable, let b = back(), tries < 4 {
            b.tap(); tries += 1
            _ = app.buttons["tab-today"].waitForExistence(timeout: 2)
        }
        XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 10), "back at the tab bar")
    }

    @MainActor
    func closeSheet(_ app: XCUIApplication) {
        let close = app.buttons["Fechar"].firstMatch
        if close.waitForExistence(timeout: 2) { close.tap(); return }
        // Front C: some answers close with their own button instead of "Fechar" (e.g. `nf-kept-close`, "Entendi").
        let own = app.buttons.matching(NSPredicate(format: "identifier ENDSWITH '-close'")).firstMatch
        XCTAssertTrue(own.waitForExistence(timeout: 5), "the sheet has a way to close")
        tapScrolling(app, own)
    }

    /// History after a relaunch: its rows (`history-row-<eventId>`), read from the real record.
    @MainActor
    func historyRows(_ app: XCUIApplication) -> XCUIElementQuery {
        app.buttons["tab-history"].tap()
        XCTAssertTrue(el(app, "screen-history").waitForExistence(timeout: 10))
        return app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'history-row-'"))
    }
}
