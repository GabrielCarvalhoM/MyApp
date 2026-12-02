import XCTest

/// The athlete's week and race the driver answers (09, 10, 04, 11b). The days are the PLAN's days: day 0 is the plan's first day, the one
/// chosen on 11b (#178): "Próxima segunda-feira", or "Hoje" with `startsToday` (a sport on day 0 then has a session due on the real clock,
/// #18). The driver taps on 09 the weekday each plan day falls on, so every journey goes through the app's weekday → plan-day mapping
/// (`OnboardingDraft.engineDay`, #187; QRE #185 P3-5).
struct LiveWeek {
    var runDays = [1, 3, 5]
    var strengthDays = [2, 4]
    /// One of `runDays` (10 "Dia do longão").
    var longRunDay = 5
    /// nil: the 5th of the month 8 weeks from today (an 8-week plan or shorter). Set: that exact day, `daysAhead` days from today (kept on
    /// a day ≤ 28 of its month, earlier by the difference), e.g. 70 for a 12-week plan (#122).
    var raceDaysAhead: Int?
    /// 11b: "Hoje" (the plan's day 0 is today) instead of "Próxima segunda-feira".
    var startsToday = false
    static let standard = LiveWeek()

    /// The weekday of 09 (0 = Monday … 6 = Sunday) that plan day `day` falls on, from the start chosen on 11b.
    func weekday(_ day: Int, today: Date = Date()) -> Int {
        guard startsToday else { return day }
        let todayWeekday = (Calendar.current.component(.weekday, from: today) + 5) % 7   // Calendar: 1 = Sunday … 7 = Saturday
        return (todayWeekday + day) % 7
    }
}

/// The live onboarding driver of the live UI tests (#101, Figma 10; C sync 4): every screen of the real onboarding tapped as an athlete
/// does, against the live composition (real CoachingHost and engine, isolated stores). Kept apart from the journeys so each file stays
/// readable; `enroll(_:_:week:atRaceDate:)` is the helper the live journeys share.
extension LiveTestCase {
    /// Waits for the step's button (`ob-next` unless named) to exist and be enabled, taps it, then waits for the next step's own element.
    @MainActor
    func tapNext(_ app: XCUIApplication, expecting next: XCUIElement?, _ step: String, button id: String = "ob-next") {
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
    func turnWheel(_ app: XCUIApplication, _ id: String, to target: Int, row: (String) -> Int?) {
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
    func count(_ app: XCUIApplication, _ id: String, times: Int, reads value: String) {
        let row = el(app, id)
        XCTAssertTrue(row.waitForExistence(timeout: 10), id)
        var tries = 0
        while !row.isHittable && tries < 8 { app.swipeUp(); tries += 1 }
        let plus = row.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(CGVector(dx: row.frame.width - 22, dy: 0))
        for _ in 0..<times { plus.tap() }
        XCTAssertEqual(row.value as? String, value, id)
    }

    /// 04 (#101): the race day on the day / month / year wheel. By default the 5th of the month 8 weeks from today, so it is always at
    /// least 7 days after the plan's start (next Monday, or today) and inside 16 weeks (D04 A, `838:3864`); `daysAhead`: that exact day.
    /// Inside 16 weeks 04 reads the plan's weeks to that day; beyond (`beyond`), it shows `838:3864` and nothing else.
    @MainActor
    func chooseRaceDate(_ app: XCUIApplication, daysAhead: Int? = nil, beyond: Bool = false) {
        let calendar = Calendar(identifier: .gregorian), now = Date()
        var target = calendar.date(byAdding: .day, value: daysAhead ?? 56, to: now)!
        if daysAhead != nil, calendar.component(.day, from: target) > 28 {
            target = calendar.date(byAdding: .day, value: 28 - calendar.component(.day, from: target), to: target)!
        }
        let day = daysAhead == nil ? 5 : calendar.component(.day, from: target)
        let month = calendar.component(.month, from: target), year = calendar.component(.year, from: target)
        let startYear = calendar.component(.year, from: now)
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR")
        let months = f.shortMonthSymbols.map { $0.replacingOccurrences(of: ".", with: "").lowercased(with: f.locale) }
        turnWheel(app, "ob-race-day", to: day, row: { Int($0) })
        turnWheel(app, "ob-race-month", to: month, row: { v in months.firstIndex(of: v).map { $0 + 1 } })
        turnWheel(app, "ob-race-year", to: year - startYear + 1, row: { Int($0).map { $0 - startYear + 1 } })
        if beyond {
            XCTAssertTrue(el(app, "ob-race-beyond").waitForExistence(timeout: 10), "04 shows the race beyond 16 weeks (838:3864)")
        } else {
            XCTAssertTrue(el(app, "ob-race-reading").waitForExistence(timeout: 10), "04 reads the plan's weeks to the race day")
            XCTAssertFalse(el(app, "ob-race-beyond").exists)
        }
    }

    /// The real onboarding (Figma 10, #101) with synthetic answers, every screen tapped as an athlete does (no `-onboardingSeed`: that is the
    /// fixture composition's), until the real engine built the plan (31 reads it), then 32 → 33 → 34 → Hoje, which reads it from the same
    /// host. Synthetic athlete: hybrid, a 10K on the 5th of the month 8 weeks from today, runs Tue/Thu/Sat (long run Sat, mornings), strength
    /// Wed/Fri (nights; 0 is Monday), 32 years, 3 run days / 90 min / longest 40 min in the last 4 weeks, 6 months–2 years of both, no result, no care item.
    /// Each step is attached (`live · onboarding · <step> (<label>)`). `week` changes the days and the race day (`LiveWeek`); `atRaceDate`
    /// runs on 04 before the race day is chosen (#61: what 04 does before and with a wrong answer).
    /// 11b "Quando você quer começar?" (#178): "Hoje" or "Próxima segunda-feira", as an athlete taps it; nothing is preselected.
    @MainActor
    func chooseStart(_ app: XCUIApplication, today: Bool) {
        tapNext(app, expecting: app.staticTexts["Quando você quer começar?"], "11b")
        let option = el(app, today ? "ob-start-today" : "ob-start-nextMonday")
        XCTAssertTrue(option.waitForExistence(timeout: 10))
        XCTAssertFalse(option.isSelected, "11b: nothing is preselected")
        tapScrolling(app, option)
    }

    @MainActor
    func enroll(_ app: XCUIApplication, _ label: String, week: LiveWeek = .standard, atRaceDate: (@MainActor (XCUIApplication) -> Void)? = nil) {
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
        atRaceDate?(app)
        chooseRaceDate(app, daysAhead: week.raceDaysAhead)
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
        for d in week.runDays { tapScrolling(app, app.buttons["ob-day-run-\(week.weekday(d))"]) }
        for d in week.strengthDays { tapScrolling(app, app.buttons["ob-day-strength-\(week.weekday(d))"]) }
        shot("09 Sua semana")
        tapNext(app, expecting: title("Qual é o dia da corrida mais longa?"), "10")
        tapScrolling(app, app.buttons["ob-pill-\(week.weekday(week.longRunDay))"])
        shot("10 Dia do longão")
        tapNext(app, expecting: title("Quanto tempo cabe em cada treino?"), "11")
        count(app, "ob-duration-run", times: 5, reads: "30 min")
        count(app, "ob-duration-long", times: 11, reads: "60 min")
        count(app, "ob-duration-strength", times: 8, reads: "45 min")
        shot("11 Duração")
        chooseStart(app, today: week.startsToday)
        shot("11b Quando começar")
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
        XCTAssertTrue(app.buttons["ob-continue-here"].waitForExistence(timeout: 10), "32 Seu plano fica neste iPhone")
        XCTAssertFalse(app.buttons["ob-account-apple"].exists, "#174 A: no account button (#28)")
        shot("32 Seu plano fica neste iPhone")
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

    /// #158 repro (CCP-ONB-1 §X.1): "Só força" with "Dor hoje" marked on 27, every screen of that flow tapped as an athlete does, until the
    /// real engine answers the clinical sign ("Retido por segurança", `838:3689`). Before CCP-ONB-1 this draft was held on 29 ("Montar meu
    /// plano" disabled) and the sign never reached the engine. Each step is attached (`live · só força + dor · <step>`).
    @MainActor
    func enrollStrengthOnlyWithPain(_ app: XCUIApplication) {
        func shot(_ step: String) { attach(app, "live · só força + dor · \(step)") }
        func title(_ text: String) -> XCUIElement { app.staticTexts[text] }
        XCTAssertTrue(app.buttons["ob-start"].waitForExistence(timeout: 10), "01 Abertura")
        app.buttons["ob-start"].tap()
        XCTAssertTrue(title("O que você quer treinar?").waitForExistence(timeout: 10), "02")
        el(app, "ob-train-strengthOnly").tap()
        shot("02 Só força")
        tapNext(app, expecting: title("E na força?"), "06")
        app.buttons["ob-pill-GENERAL"].tap()
        tapNext(app, expecting: title("Objetivo · etapa 1 de 4 concluída"), "08")
        shot("08 Respiro objetivo")
        tapNext(app, expecting: title("Em quais dias você treina?"), "09")
        for d in [1, 3] { tapScrolling(app, app.buttons["ob-day-strength-\(d)"]) }
        shot("09 Sua semana")
        tapNext(app, expecting: title("Quanto tempo cabe em cada treino?"), "11")
        count(app, "ob-duration-strength", times: 8, reads: "45 min")
        chooseStart(app, today: false)
        tapNext(app, expecting: title("Onde você treina força?"), "12")
        app.buttons["ob-pill-fullGym"].tap()
        tapNext(app, expecting: title("Rotina · etapa 2 de 4 concluída"), "16")
        tapNext(app, expecting: title("Como podemos te chamar?"), "17")
        tapNext(app, expecting: title("Qual é a sua idade?"), "18")
        turnWheel(app, "ob-age", to: 32 - 9, row: { Int($0).map { $0 - 9 } })
        tapNext(app, expecting: title("Altura e peso"), "19")
        tapNext(app, expecting: title("Quer usar seus dados do Apple Saúde?"), "20", button: "ob-skip")   // "Pular"
        tapNext(app, expecting: title("Há quanto tempo você treina força?"), "25", button: "ob-skip")   // "Agora não"
        app.buttons["ob-pill-sixMonthsToTwoYears"].tap()
        count(app, "ob-strength-days", times: 3, reads: "2 dias")
        tapNext(app, expecting: title("Algum destes vale para você hoje?"), "27")
        tapScrolling(app, app.buttons["ob-care-pain"])
        shot("27 Cuidados · Dor hoje")
        tapNext(app, expecting: app.buttons["ob-care-confirm"], "27b")
        shot("27b Confirmar")
        app.buttons["ob-care-confirm"].tap()
        XCTAssertTrue(title("Você · etapa 3 de 4 concluída").waitForExistence(timeout: 10), "28")
        tapNext(app, expecting: title("Como seus dados são usados"), "29")
        shot("29 Seus dados · Montar meu plano ligado")
        tapNext(app, expecting: nil, "envio ao motor", button: "ob-build")
        XCTAssertTrue(title("Por enquanto, sem treinos prescritos").waitForExistence(timeout: 60), "the real engine routed the sign (838:3689)")
        XCTAssertFalse(el(app, "state-operational-error").exists)
        XCTAssertFalse(app.buttons["tab-today"].exists, "no plan: the engine enrolled nothing")
        shot("838-3689 Retido por segurança (motor real)")
    }
}
