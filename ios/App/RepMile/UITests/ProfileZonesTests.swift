import XCTest

/// Perfil (70) and Zonas de FC (71) on the dedicated simulator. Every bpm on screen is the fixture's (handoff addendum §5).
final class ProfileZonesTests: XCTestCase {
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
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor
    private func openZones(_ scenario: String) -> XCUIApplication {
        let app = launch(scenario)
        XCTAssertTrue(app.buttons["open-profile"].waitForExistence(timeout: 10))
        app.buttons["open-profile"].tap()
        XCTAssertTrue(app.buttons["profile-hr-zones"].waitForExistence(timeout: 5))
        app.buttons["profile-hr-zones"].tap()
        XCTAssertTrue(el(app, "screen-hr-zones").waitForExistence(timeout: 5))
        return app
    }

    @MainActor
    func testAgeEstimateZonesMatchTheFixture() {
        let app = openZones("zones-age30")
        XCTAssertTrue(app.staticTexts["Estimada pela sua idade: 30 anos → 190 bpm"].exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'Você pode informar a sua'")).firstMatch.exists, "C3")
        for (z, label) in [("Z1", "até 123"), ("Z2", "124–153"), ("Z3", "154–169"), ("Z4", "170–184"), ("Z5", "acima de 184")] {
            XCTAssertTrue(el(app, "hr-zone-\(z)").label.contains(label), z)
        }
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] 'limiar' OR label CONTAINS[c] 'anaeróbico'")).firstMatch.exists, "C8")
        attach(app, "71 — estimada pela idade (1102:4302)")
    }

    @MainActor
    func testCustomLimitsHaveNoPercentages() {
        let app = openZones("zones-custom")
        for (z, label) in [("Z1", "até 130"), ("Z2", "131–150"), ("Z3", "151–165"), ("Z4", "166–180"), ("Z5", "acima de 180")] {
            XCTAssertTrue(el(app, "hr-zone-\(z)").label.contains(label), z)
            XCTAssertFalse(el(app, "hr-zone-\(z)").label.contains("%"), z)
        }
        attach(app, "71 — limites personalizados (1102:4428)")
    }

    @MainActor
    func testConflictShowsBothValuesAndNoAgeShowsReason() {
        var app = openZones("zones-conflict")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS '180 e 192'")).firstMatch.exists, "C2: both values")
        attach(app, "71 — conflito de referências")
        app.terminate()
        app = openZones("zones-noage")
        XCTAssertTrue(el(app, "hr-unavailable").exists)
        attach(app, "71 — sem zonas (845:4225)")
    }

    @MainActor
    func testDeclaredMaximumSavedAndInvalidLimitsRefusedByTheEngine() {
        let app = openZones("zones-age30")
        app.buttons["hr-enter-max"].tap()
        let f = app.textFields["hr-max-field"]
        XCTAssertTrue(f.waitForExistence(timeout: 5))
        f.tap(); f.typeText("195")
        app.buttons["hr-save"].tap()
        XCTAssertTrue(app.staticTexts["Salvo. As zonas passam a usar o que você informou."].waitForExistence(timeout: 5))
        app.buttons["Fechar"].firstMatch.tap()
        let customize = app.buttons["hr-customize"]
        XCTAssertTrue(customize.waitForExistence(timeout: 5))
        customize.tap()
        for (i, v) in ["150", "140", "160", "170"].enumerated() {
            let t = app.textFields["hr-limit-\(i + 1)"]; XCTAssertTrue(t.waitForExistence(timeout: 5)); t.tap(); t.typeText(v)
        }
        app.buttons["hr-save"].tap()
        XCTAssertTrue(app.staticTexts["Os limites precisam subir de Z1 a Z4."].waitForExistence(timeout: 5))
    }

    /// #58: after "salvo" the model is read again and the zones screen is drawn from that read. The fixture reader is static per scenario, so
    /// the re-read returns the same capture: this asserts the screen after the reload still shows the engine's zones, not the new values.
    @MainActor
    func testSavedMaximumReadsTheZonesAgain() {
        let app = openZones("zones-age30")
        app.buttons["hr-enter-max"].tap()
        let f = app.textFields["hr-max-field"]
        XCTAssertTrue(f.waitForExistence(timeout: 5))
        f.tap(); f.typeText("195")
        app.buttons["hr-save"].tap()
        XCTAssertTrue(app.staticTexts["Salvo. As zonas passam a usar o que você informou."].waitForExistence(timeout: 5))
        app.buttons["Fechar"].firstMatch.tap()
        XCTAssertTrue(el(app, "hr-zones").waitForExistence(timeout: 5))
        XCTAssertTrue(el(app, "hr-zone-Z2").label.contains("124–153"), "the re-read capture (static per scenario)")
        attach(app, "71 — depois de salvar, relido")
    }

    @MainActor
    private func openDataPrivacy(_ scenario: String) -> XCUIApplication {
        let app = launch(scenario)
        XCTAssertTrue(app.buttons["open-profile"].waitForExistence(timeout: 10))
        app.buttons["open-profile"].tap()
        let row = app.buttons["profile-data-privacy"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        var tries = 0
        while !row.isHittable && tries < 4 { app.swipeUp(); tries += 1 }
        row.tap()
        XCTAssertTrue(el(app, "screen-data-privacy").waitForExistence(timeout: 5))
        return app
    }

    /// #58 / #163 B5: before a write the state is unknown (one menu, never "Dar" and "Retirar" side by side); a recorded revocation shows the
    /// switch off, with no error.
    @MainActor
    func testRecordedConsentShowsItsStateWithoutError() {
        let app = openDataPrivacy("today")
        let menu = el(app, "consent-menu-LEARNING")
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Dar consentimento"].exists, "no grant button on screen before the menu opens")
        XCTAssertFalse(app.buttons["Retirar consentimento"].exists, "no revoke button on screen before the menu opens")
        var tries = 0
        while !menu.isHittable && tries < 4 { app.swipeUp(); tries += 1 }
        menu.tap()
        let revoke = app.buttons["Retirar consentimento"].firstMatch
        XCTAssertTrue(revoke.waitForExistence(timeout: 5))
        revoke.tap()
        let sw = el(app, "consent-switch-LEARNING")
        XCTAssertTrue(sw.waitForExistence(timeout: 5))
        XCTAssertEqual(sw.value as? String, "Desligado")
        XCTAssertFalse(el(app, "consent-menu-LEARNING").exists)
        XCTAssertFalse(el(app, "consent-failed-LEARNING").exists)
        XCTAssertTrue(el(app, "consent-menu-HEALTH_SIGNALS").exists, "another purpose stays unknown")
        XCTAssertTrue(el(app, "consent-menu-COACHING").exists, "coaching stays revocable in the app (K13 open)")
        attach(app, "842:1948 — consentimento registrado (Aprendizado desligado)")
    }

    @MainActor
    func testEraseAccountReachesTheErasedState() {
        let app = openDataPrivacy("today")
        let erase = app.buttons["profile-erase-account"]
        var tries = 0
        while !erase.isHittable && tries < 4 { app.swipeUp(); tries += 1 }
        erase.tap()
        app.buttons["profile-erase-confirm"].firstMatch.tap()
        XCTAssertTrue(el(app, "state-gone").waitForExistence(timeout: 5))
    }

    /// #163: Perfil (`512:985`) and Dados e privacidade (`842:1948`) in both appearances; no developer copy, no row the app cannot back.
    @MainActor
    func testPerfilCapturesInBothAppearances() {
        let original = XCUIDevice.shared.appearance
        addTeardownBlock { @MainActor in XCUIDevice.shared.appearance = original }
        for (appearance, name) in [(XCUIDevice.Appearance.light, "claro"), (.dark, "escuro")] {
            XCUIDevice.shared.appearance = appearance
            _ = XCTWaiter.wait(for: [XCTestExpectation(description: "appearance")], timeout: 1.5)
            let app = launch("today")
            XCTAssertTrue(app.buttons["open-profile"].waitForExistence(timeout: 10))
            app.buttons["open-profile"].tap()
            XCTAssertTrue(el(app, "screen-profile").waitForExistence(timeout: 5))
            XCTAssertFalse(el(app, "profile-synthetic").exists)
            XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'quando houver'")).firstMatch.exists)
            for id in ["profile-close", "profile-hr-zones", "profile-language", "profile-data-privacy"] { XCTAssertTrue(el(app, id).exists, id) }
            Thread.sleep(forTimeInterval: 0.8)
            attach(app, "i163 512-985 perfil · \(name)")
            app.buttons["profile-data-privacy"].tap()
            XCTAssertTrue(el(app, "screen-data-privacy").waitForExistence(timeout: 5))
            Thread.sleep(forTimeInterval: 0.8)
            attach(app, "i163 842-1948 dados-e-privacidade · \(name)")
            app.swipeUp(); Thread.sleep(forTimeInterval: 0.8)
            attach(app, "i163 842-1948 dados-e-privacidade-rolado · \(name)")
            app.buttons["privacy-back"].tap()
            app.buttons["profile-close"].tap()
            XCTAssertTrue(app.buttons["tab-today"].waitForExistence(timeout: 5), "close returns to Hoje")
            app.terminate()
        }
    }
}
