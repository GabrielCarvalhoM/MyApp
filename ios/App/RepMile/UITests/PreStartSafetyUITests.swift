import XCTest

/// QRE #188 P1-1 (SSCTR #161 C6): before the plan's first day the safety path is closed (`PlanStart.changesOpen`). An unplanned run stays
/// allowed then, and a "sim" to its symptom question shows the interim instruction (stop and seek care) instead of opening "Não estou
/// 100%": never a hold with no route (`nf-held`); the report stays, to save.
final class PreStartSafetyUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    func testBeforeTheStartASymptomShowsTheInterimInstructionNeverAHold() {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "i178-thu-onboarded", "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        func el(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
        XCTAssertTrue(app.buttons["tab-add"].waitForExistence(timeout: 15))
        app.buttons["tab-add"].tap()
        XCTAssertTrue(app.buttons["add-run-now"].waitForExistence(timeout: 5), "an unplanned run stays allowed before the start")
        app.buttons["add-run-now"].tap()
        XCTAssertTrue(el("run-timer").waitForExistence(timeout: 10))
        if !app.buttons["run-finish"].exists { app.buttons["run-pause"].tap() }
        app.buttons["run-finish"].tap()
        app.buttons["run-finish-confirm"].firstMatch.tap()
        XCTAssertTrue(el("screen-report").waitForExistence(timeout: 5))
        app.buttons["report-unusual-yes"].tap()
        let notice = el("prestart-urgent")
        XCTAssertTrue(notice.waitForExistence(timeout: 5), "the interim instruction, at once")
        XCTAssertTrue(notice.label.contains("Pare agora e procure atendimento médico urgente"), notice.label)
        XCTAssertFalse(el("flow-not-feeling-100").exists, "the safety path stays closed before the start")
        XCTAssertFalse(el("nf-held").exists, "never a hold with no route")
        XCTAssertTrue(el("screen-report").exists && app.buttons["report-save"].exists, "the report stays, to save")
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "i188 prestart-urgent relato antes do inicio"; a.lifetime = .keepAlways; add(a)
        // QRE #188 r2 P3: the report is really saved; a "screen required" answer's action keeps the safety path closed too.
        answerReportScreen(app)
        let save = app.buttons["report-save"]
        scrollToReach(app, save)
        XCTAssertTrue(save.isEnabled)
        save.tap()
        let saved = el("report-saved"), screen = el("report-screen-required")
        XCTAssertTrue(saved.waitForExistence(timeout: 10) || screen.exists, "the report is answered: saved, or a screen required")
        if screen.exists {
            scrollToReach(app, screen.buttons.firstMatch)
            screen.buttons.firstMatch.tap()
            XCTAssertFalse(el("flow-not-feeling-100").waitForExistence(timeout: 3), "the banner's action keeps the path closed before the start")
            XCTAssertTrue(notice.exists)
        }
        XCTAssertFalse(el("nf-held").exists)
    }
}
