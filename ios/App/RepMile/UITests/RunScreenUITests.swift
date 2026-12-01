import XCTest

/// #163 B6: the run screen as the V1 Figma row "sem FC ao vivo" (`879:2007`) and the paused state (`659:335`). Running: the step and its
/// countdown, the effort, the totals and "Pausar" (no "Encerrar"); paused: "Pausada", "Até agora", the pause note, "Encerrar" and
/// "Retomar". The fixture scenario `today` starts Sunday's long run; location is scripted (`-simulatedLocation`), the run counts by time.
final class RunScreenUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(_ scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", scenario, "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func shot(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1.0)
        let mode = XCUIDevice.shared.appearance == .dark ? "escuro" : "claro"
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "i163 \(name) · pt-BR-\(mode)"; a.lifetime = .keepAlways; add(a)
    }

    @MainActor
    func testRunningAndPausedControlsFollowTheFigma() {
        let app = launch("today")
        app.buttons["today-start"].tap()
        XCTAssertTrue(el(app, "run-timer").waitForExistence(timeout: 10))
        XCTAssertTrue(el(app, "run-step").exists, "the step the recorder is in")
        XCTAssertTrue(el(app, "run-local-distance").exists, "tempo total and distância")
        XCTAssertFalse(app.buttons["run-finish"].exists, "879:2089: running shows Pausar only")
        XCTAssertFalse(app.staticTexts["Na faixa"].exists, "no live pace verdict (K29)")
        shot(app, "40 879-2007 Execucao (correndo)")
        app.buttons["run-pause"].tap()
        XCTAssertTrue(app.staticTexts["Pausada"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["A pausa não entra no tempo"].exists)
        XCTAssertTrue(app.buttons["run-finish"].exists, "659:401: Encerrar when paused")
        XCTAssertEqual(app.buttons["run-pause"].label, "Retomar")
        shot(app, "40 659-335 Execucao (pausada)")
        app.buttons["run-finish"].tap()
        XCTAssertTrue(app.buttons["run-finish-confirm"].firstMatch.waitForExistence(timeout: 3), "Encerrar asks before finishing")
    }
}
