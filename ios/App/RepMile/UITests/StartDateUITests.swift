import XCTest

/// #178 (11b "Quando você quer começar?", exploration `1761:187` / `1761:399`) and #175 A (Hoje before the plan starts, `1693:504`; the plan
/// starting today, `1762:445`), on the dedicated simulator. Lucas' answers are seeded up to 11 Duração (`-onboardingSeed no-start`: nothing
/// chosen on 11b), then each journey taps 11 → 11b → … → 29 → 31 → 34 → Hoje. Fixture composition: after the intake, the plan read is the real
/// engine's plan for that start (`Captures/i178-today-*`, `lucas-*` for a Monday, `i178-thu-*`), selected with `-afterOnboarding`.
final class StartDateUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    @MainActor
    private func launch(after scenario: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-scenario", "no-data", "-simulatedLocation", "-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR",
                               "-onboardingSeed", "no-start", "-onboardingStep", "duration", "-onboardingPhase", "form", "-afterOnboarding", scenario]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["screen-onboarding"].waitForExistence(timeout: 15))
        return app
    }
    @MainActor private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement { app.descendants(matching: .any)[id] }
    @MainActor
    private func attach(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    @MainActor
    private func waitEnabled(_ e: XCUIElement, _ enabled: Bool = true, _ what: String) {
        let p = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND isEnabled == %@", NSNumber(value: enabled)), object: e)
        XCTAssertEqual(XCTWaiter.wait(for: [p], timeout: 10), .completed, what)
    }
    @MainActor
    private func text(_ app: XCUIApplication, containing s: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
    }

    /// 11 → 11b: nothing marked, Continuar off until a choice.
    @MainActor
    private func openElevenB(_ app: XCUIApplication, shot: Bool) {
        XCTAssertTrue(app.staticTexts["Quanto tempo cabe em cada treino?"].waitForExistence(timeout: 10), "11 Duração")
        if shot { attach(app, "178 11 836-546 duração") }
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.staticTexts["Quando você quer começar?"].waitForExistence(timeout: 10), "11b")
        waitEnabled(app.buttons["ob-next"], false, "11b: nothing preselected, no Continuar")
        for id in ["ob-start-today", "ob-start-nextMonday", "ob-start-custom"] {
            XCTAssertTrue(el(app, id).exists, id)
            XCTAssertFalse(el(app, id).isSelected, "\(id) is not preselected")
        }
        if shot { attach(app, "178 11b 1761-187 quando começar · nada marcado") }
    }

    /// "qua, 2 dez" (pt-BR, as `OBText.weekdayCommaDayMonth` writes it).
    static func dayShort(_ d: Date) -> String {
        func f(_ t: String) -> String {
            let x = DateFormatter(); x.locale = Locale(identifier: "pt_BR"); x.setLocalizedDateFormatFromTemplate(t)
            return x.string(from: d).replacingOccurrences(of: ".", with: "").lowercased()
        }
        return f("EEE") + ", " + f("d") + " " + f("MMM")
    }
    static func days(_ n: Int, from d: Date = Date()) -> Date { Calendar.current.date(byAdding: .day, value: n, to: d)! }
    static var nextMonday: Date { Calendar.current.nextDate(after: Date(), matching: DateComponents(weekday: 2), matchingPolicy: .nextTime)! }

    /// 11b → 29 → 31 → 32 → 33 → 34 → Hoje, through every remaining question (answered by the seed).
    @MainActor
    private func buildAndGoToday(_ app: XCUIApplication, label: String, startsOn: Date) {
        app.buttons["ob-next"].tap()
        XCTAssertTrue(app.staticTexts["Onde você treina força?"].waitForExistence(timeout: 10), "12 after 11b")
        var n = 0
        while !app.buttons["ob-build"].exists && n < 30 {
            // 20 Apple Saúde: connecting is held (D15); "Agora não" answers it.
            if app.buttons["ob-health-connect"].exists { app.buttons["ob-skip"].tap(); n += 1; continue }
            waitEnabled(app.buttons["ob-next"], true, "Continuar (\(n))"); app.buttons["ob-next"].tap(); n += 1
        }
        waitEnabled(app.buttons["ob-build"], true, "29: the chosen start can be sent")
        // QRE #187 P2-3 / P3-F: 29 names the day chosen on 11b ("O plano começa qua, 2 dez."), the date itself, not only the sentence.
        XCTAssertEqual(el(app, "ob-data-start").label, "O plano começa \(Self.dayShort(startsOn)).")
        app.buttons["ob-build"].tap()
        XCTAssertTrue(app.buttons["ob-save"].waitForExistence(timeout: 20), "31 Plano pronto")
        attach(app, "178 31 837-1144 plano pronto · \(label)")
        app.buttons["ob-save"].tap()
        XCTAssertTrue(app.buttons["ob-continue-here"].waitForExistence(timeout: 10))
        app.buttons["ob-continue-here"].tap()
        XCTAssertTrue(app.buttons["ob-test-continue"].waitForExistence(timeout: 10))
        app.buttons["ob-test-continue"].tap()
        XCTAssertTrue(app.buttons["ob-go-today"].waitForExistence(timeout: 10), "34 Primeira semana")
        attach(app, "178 34 837-1239 primeira semana · \(label)")
        app.buttons["ob-go-today"].tap()
        XCTAssertTrue(el(app, "screen-today").waitForExistence(timeout: 15), "Hoje")
    }

    /// "Hoje": the row names today and week 1 from today; the plan starts today and Hoje shows today's training as usual (`1762:445`).
    @MainActor
    func testTodayStartsThePlanToday() {
        let app = launch(after: "i178-today-onboarded")
        openElevenB(app, shot: true)
        el(app, "ob-start-today").tap()
        waitEnabled(app.buttons["ob-next"], true, "Hoje chosen")
        XCTAssertTrue(el(app, "ob-start-today").isSelected)
        XCTAssertTrue(el(app, "ob-start-today").label.contains("A semana 1 vai de hoje"), el(app, "ob-start-today").label)
        attach(app, "178 11b 1761-187 quando começar · hoje")
        buildAndGoToday(app, label: "começa hoje", startsOn: Date())
        let headline = el(app, "today-headline")
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertFalse(headline.label.contains("Seu plano começa"), "no waiting state: the plan started today")
        XCTAssertTrue(text(app, containing: "semana 1 de 12").exists, "week 1 runs from today")
        XCTAssertTrue(app.buttons["today-start"].waitForExistence(timeout: 10), "today's training can start")
        attach(app, "175 20 1762-445 hoje · plano começou hoje")
    }

    /// "Próxima segunda-feira": the row names the Monday; the plan of a Monday start (`Captures/lucas-*`).
    @MainActor
    func testNextMondayStartsOnMonday() {
        let app = launch(after: "lucas-onboarded")
        openElevenB(app, shot: false)
        el(app, "ob-start-nextMonday").tap()
        waitEnabled(app.buttons["ob-next"], true, "Próxima segunda-feira chosen")
        XCTAssertTrue(el(app, "ob-start-nextMonday").label.contains("Seg,"), el(app, "ob-start-nextMonday").label)
        XCTAssertTrue(el(app, "ob-start-nextMonday").label.contains("A semana 1 vai de seg,"))
        attach(app, "178 11b 1761-187 quando começar · próxima segunda")
        buildAndGoToday(app, label: "começa segunda", startsOn: Self.nextMonday)
        attach(app, "175 20 1693-504 hoje · antes do início · segunda")
    }

    /// "Escolher data": the calendar opens on the screen (today to +28), a day is picked, week 1 is named; Hoje then waits for that day
    /// (`1693:504`): the real date, no session to start or move, the first one viewable, no "Algo mudou?" while the pre-start gate is closed (#161).
    @MainActor
    func testAPickedDayStartsThePlanThatDay() {
        let app = launch(after: "i178-thu-onboarded")
        openElevenB(app, shot: false)
        el(app, "ob-start-custom").tap()
        XCTAssertTrue(el(app, "ob-start-calendar").waitForExistence(timeout: 10), "the calendar opens on the screen")
        waitEnabled(app.buttons["ob-next"], false, "no day picked yet")
        let f = DateFormatter(); f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        let cal = Calendar.current, now = Date()
        let past = f.string(from: cal.date(byAdding: .day, value: -1, to: now)!), beyond = f.string(from: cal.date(byAdding: .day, value: 29, to: now)!)
        let pick = f.string(from: cal.date(byAdding: .day, value: 2, to: now)!)
        // The calendar opens on today's month and draws it whole: yesterday and +29 are on it exactly when they share today's month, and
        // then they are off (QRE #187 P3-5: an explicit expectation, never "if it exists").
        let month = { (d: String) in String(d.prefix(7)) }, shown = month(f.string(from: now))
        for (d, what) in [(past, "yesterday"), (beyond, "+29")] {
            let cell = el(app, "ob-start-day-\(d)")
            XCTAssertEqual(cell.exists, month(d) == shown, "\(what) drawn only on its own month")
            XCTAssertTrue(month(d) != shown || !cell.isEnabled, "\(what) is off")
        }
        attach(app, "178 11b 1761-399 quando começar · calendário")
        let day = el(app, "ob-start-day-\(pick)")
        if !day.exists { app.buttons["Próximo mês"].tap() }
        XCTAssertTrue(day.waitForExistence(timeout: 5), pick)
        day.tap()
        waitEnabled(app.buttons["ob-next"], true, "a day picked")
        XCTAssertTrue(el(app, "ob-start-note").label.contains("A semana 1 vai de"), el(app, "ob-start-note").label)
        attach(app, "178 11b 1761-399 quando começar · dia escolhido")
        buildAndGoToday(app, label: "dia escolhido", startsOn: Self.days(2))
        let headline = el(app, "today-headline")
        XCTAssertTrue(headline.waitForExistence(timeout: 10))
        XCTAssertTrue(headline.label.contains("Seu plano começa quinta, 3 dez"), headline.label)
        XCTAssertTrue(text(app, containing: "antes da semana 1").exists)
        XCTAssertFalse(app.buttons["today-start"].exists, "nothing to start before the plan")
        attach(app, "175 20 1693-504 hoje · antes do início · data escolhida")
        // The first training day can be looked at, never started.
        let view = el(app, "today-focus-view")
        XCTAssertTrue(view.waitForExistence(timeout: 10))
        XCTAssertTrue(view.label.hasPrefix("Ver o treino de"), view.label)
        view.tap()
        XCTAssertTrue(app.buttons["session-start"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["session-start"].isEnabled, "a session of a plan not started yet cannot start")
        XCTAssertTrue(el(app, "session-start-reason").label.contains("Seu plano começa"), el(app, "session-start-reason").label)
        XCTAssertFalse(app.buttons["session-cant-this-day"].exists, "nothing of the plan moves before its first day (QRE #187 P2-2)")
        attach(app, "175 31 hoje · treino antes do início · sem começar")
        el(app, "session-back").tap()
        // Before the start Hoje gives the date and the Plano; "Algo mudou antes de começar?" waits behind `PreStartSafetyGate` (#161).
        XCTAssertTrue(app.buttons["tab-plan"].waitForExistence(timeout: 10))
        app.swipeUp()
        XCTAssertFalse(el(app, "today-changed").exists, "closed until #161 (QRE #187 P1-2)")
        attach(app, "175 20 1791-4888 hoje · antes do início · sem algo mudou")
    }
}
