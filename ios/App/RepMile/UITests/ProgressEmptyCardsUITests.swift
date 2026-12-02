import XCTest

/// #208 (Founder, 02/12): Progresso (`728:68` Geral, `729:478` Corrida, `730:748` Força) and Plano › Mês (`596:1403`) always show their
/// cards. Week 1 with nothing done (`i178-today-onboarded`: the real engine's plan starting today, an empty record): real zeros where zero
/// is true ("0 de 7"), an empty state that names the milestone elsewhere. Screenshots named "i208 <node> …" are the evidence captures, taken
/// in light and dark in one run.
final class ProgressEmptyCardsUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "i178-today-onboarded", "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor private func text(_ app: XCUIApplication, _ t: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", t)).firstMatch
    }
    @MainActor private func attach(_ app: XCUIApplication, _ name: String, _ mode: String) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "settle")], timeout: 0.8)   // let a scroll or the bars come to rest
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = "i208 \(name) · pt-BR-\(mode)"; a.lifetime = .keepAlways; add(a)
    }
    @MainActor private func scroll(_ app: XCUIApplication, to e: XCUIElement) {
        var tries = 0
        while !(e.exists && e.isHittable) && tries < 6 { app.swipeUp(); tries += 1 }
        XCTAssertTrue(e.exists, e.debugDescription)
    }

    @MainActor
    func testWeekOneNothingDoneShowsEveryCard() {
        let original = XCUIDevice.shared.appearance
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = original }
        for (appearance, mode) in [(XCUIDevice.Appearance.light, "claro"), (.dark, "escuro")] {
            XCUIDevice.shared.appearance = appearance
            let app = launch()
            app.buttons["tab-progress"].tap()

            // Geral: the plan's real zero against the week's 7 planned sessions, never "0 de 0".
            let summary = el(app, "progress-summary")
            XCTAssertTrue(summary.waitForExistence(timeout: 10))
            XCTAssertTrue(text(app, "de 7 previstas").exists)
            XCTAssertTrue(text(app, "Semana 1 de 12: 0 feitas de 7 previstas.").exists)
            attach(app, "60 728-68 Geral (topo)", mode)
            scroll(app, to: el(app, "progress-split"))
            XCTAssertTrue(text(app, "A divisão do tempo aparece quando uma semana do plano fechar com treino feito.").exists)
            attach(app, "60 728-68 Geral (planejado e feito)", mode)
            scroll(app, to: el(app, "progress-loads"))
            XCTAssertTrue(el(app, "progress-capacity").exists, "the plan's race: the capacity card")
            XCTAssertTrue(text(app, "As cargas aparecem depois do primeiro treino de força registrado com carga.").exists)
            attach(app, "60 728-68 Geral (capacidade e cargas)", mode)

            // Corrida: the engine's estimates and the intake result.
            for _ in 0..<4 { app.swipeDown() }
            app.buttons["progress-tab-run"].tap()
            XCTAssertTrue(el(app, "progress-estimates").waitForExistence(timeout: 5))
            XCTAssertTrue(el(app, "progress-results").exists)
            attach(app, "60 729-478 Corrida", mode)

            // Força: loads empty, planned sets against zero executed.
            app.buttons["progress-tab-strength"].tap()
            XCTAssertTrue(el(app, "progress-loads").waitForExistence(timeout: 5))
            XCTAssertTrue(text(app, "As cargas aparecem depois do primeiro treino de força registrado com carga.").exists)
            XCTAssertTrue(el(app, "progress-strength").exists)
            attach(app, "60 730-748 Forca", mode)

            // Plano › Mês: "No plano até hoje" on the plan's first day.
            app.buttons["tab-plan"].tap()
            XCTAssertTrue(app.buttons["plan-segment-month"].waitForExistence(timeout: 10))
            app.buttons["plan-segment-month"].tap()
            let card = el(app, "plan-month-card")
            scroll(app, to: card)
            app.swipeUp()                                                    // the card clear of the floating tab bar
            XCTAssertTrue(card.label.contains("Nesta semana") && card.label.contains("0 feitas de 7 previstas"), card.label)
            XCTAssertFalse(card.label.contains("Nenhuma sessão ficou por fazer"), card.label)
            attach(app, "30 596-1403 Plano Mes", mode)
            app.terminate()
        }
    }
}
