import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #147 B (Founder, comment 7328651234; SSCTR ruling r1 of 01/12): the athlete is never asked a shift or an order, none is sent, and no screen
/// names one. On CCP-ONB-1 the turns are omitted (nil, QRE #188 P2-2); the engine plans by day without them (replay `results/i147-i174-day-based/scratch/i147-turnless-replay.mjs`); captures
/// `double-day-*` are its real answers for Lucas on Thursday 29 Oct, his double day.
@MainActor
final class DayBasedTrainingTests: XCTestCase {
    private static let slotWords = ["manhã", "tarde", "noite", "morning", "evening", "mañana", "horário", "1º", "2º", "próxima", "depois", "primeiro"]

    // MARK: 09 Sua semana: days only

    func testTheWeekIsAnsweredWithDaysAloneAndNoShiftIsSent() throws {
        let d = OnboardingTests.lucas()
        XCTAssertTrue(d.answered(.week), "09 needs days, never a shift")
        let a = try OnboardingTests.answers(d, start: "2026-10-26", today: "2026-10-24")
        XCTAssertNil(a.schedule.runTurn, "no shift invented (never AM/PM, never \"\"): omitted")
        XCTAssertNil(a.schedule.strengthTurn)
        XCTAssertNil(a.schedule.sameTurnConfirmed, "no order confirmation invented")
        XCTAssertNil(a.schedule.temporaryPreference)
        let json = String(decoding: try JSONEncoder().encode(a.schedule), as: UTF8.self)
        for key in ["runTurn", "strengthTurn", "sameTurnConfirmed", "temporaryPreference"] { XCTAssertFalse(json.contains(key), key) }
    }

    /// A draft saved before #147 B (with the 09 chips answered) still opens; the old shift is dropped, never sent.
    func testADraftSavedWithAShiftStillOpensAndForgetsIt() throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(OnboardingTests.lucas())) as! [String: Any]
        json["runTurn"] = "night"; json["strengthTurn"] = "morning"
        let d = try JSONDecoder().decode(OnboardingDraft.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(d, OnboardingTests.lucas())
        let a = try OnboardingTests.answers(d, start: "2026-10-26", today: "2026-10-24")
        XCTAssertEqual([a.schedule.runTurn, a.schedule.strengthTurn], [nil, nil])
    }

    /// 09 (`862:2271`), 16 (`836:882`) and 30 (`837:1059`), as the canonical frames say them for Lucas (Thursday with both).
    func testTheSharedDayIsADayNeverAShiftOrAnOrder() {
        let d = OnboardingTests.lucas()
        XCTAssertEqual(OBText.sharedDays(d), "Quinta tem corrida e força. A ordem e a hora ficam com você.")
        XCTAssertEqual(OBText.routineBody(d), "4 corridas e 3 de força. Quinta com os dois; a hora e a ordem são suas. Sexta livre.")
        XCTAssertEqual(OBText.sharedDaysBuilding(d), "Quinta: corrida e força no mesmo dia")
        XCTAssertEqual(L.t("ob.week.representation"), "Corrida em cima e força embaixo é só a forma de mostrar.")
        var two = d; two.strengthDays = [1, 3]
        XCTAssertEqual(OBText.sharedDays(two), "Terça e quinta têm corrida e força. A ordem e a hora ficam com você.")
        var none = d; none.strengthDays = [0, 2]
        XCTAssertNil(OBText.sharedDays(none))
        XCTAssertNil(OBText.sharedDaysBuilding(none))
        XCTAssertFalse(OBText.routineBody(none).contains("com os dois"))
        for t in [OBText.sharedDays(d), OBText.routineBody(d), OBText.sharedDaysBuilding(d), OBText.sharedDays(two)].compactMap({ $0 }) {
            for w in ["manhã", "tarde", "noite", "turno", "primeiro", "depois"] { XCTAssertFalse(t.lowercased().contains(w), "\(t) names \(w)") }
        }
        for key in ["ob.turn.morning", "ob.turn.afternoon", "ob.turn.night", "ob.turnPhrase.night", "ob.week.adjust"] {
            XCTAssertEqual(L.t(key), key, "\(key) still in the copy table")
        }
    }

    // MARK: Hoje on the double day

    private func today(_ scenario: String) throws -> TodayContent {
        let plan = try Repo.store.decode(PlanView.self, scenario + "-plan", at: "view")
        let logged = try Repo.store.decode(LoggedEntries.self, scenario + "-logged")
        return TodayContent.build(plan: plan, logged: logged, presentation: nil, weekPlan: nil, holdLayout: true) { _ in .startable }
    }

    /// SSCTR line 3 (`572:203`): both sessions read "Hoje" until one is done; no "Próxima", no ordinal, no shift.
    func testBothSessionsOfTheDoubleDayReadHojeUntilOneIsDone() throws {
        let c = try today("double-day")
        let marks = try XCTUnwrap(c.days.first { $0.isToday }).marks
        XCTAssertEqual(marks.count, 2)
        XCTAssertEqual(Set(marks.map(\.sport)), [.run, .strength])
        XCTAssertEqual(marks.map(\.label), ["Hoje", "Hoje"])
        XCTAssertEqual(c.weekLabel, L.t("today.week.label.double"))
        assertNoSlot([c.heroLead, c.heroRest, c.body ?? "", c.weekLabel, c.summary ?? ""] + marks.flatMap { [$0.label, $0.title] + $0.details })
    }

    /// `508:69`: the strength done at 07:00 reads "Feito"; the run still reads "Hoje".
    func testOnceTheStrengthIsDoneTheRunStillReadsHoje() throws {
        let c = try today("double-day-strength-done")
        let marks = try XCTUnwrap(c.days.first { $0.isToday }).marks
        XCTAssertEqual(marks.first { $0.sport == .strength }?.status, .done)
        XCTAssertEqual(marks.first { $0.sport == .strength }?.label, L.t("today.card.done"))
        XCTAssertEqual(marks.first { $0.sport == .run }?.label, "Hoje")
        XCTAssertEqual(c.next?.sport, .run)
        assertNoSlot([c.heroLead, c.heroRest, c.body ?? "", c.weekLabel] + marks.map(\.label))
    }

    /// QRE #188 P2-1, #192 A (approved by the Founder, comment 7333135338): the highlight and the start follow the athlete's pick; without one
    /// the session drawn on top has them (a display position). A pick that is not a session of today still to do is ignored.
    func testTheAthletePicksWhichSessionOfTheDoubleDayToStart() throws {
        let plan = try Repo.store.decode(PlanView.self, "double-day-plan", at: "view")
        let logged = try Repo.store.decode(LoggedEntries.self, "double-day-logged")
        func build(_ pick: String?) -> TodayContent {
            TodayContent.build(plan: plan, logged: logged, presentation: nil, weekPlan: nil, holdLayout: true, selected: pick) { _ in .startable }
        }
        XCTAssertEqual(build(nil).next?.session.id, "w0-run-d3", "the card on top by default")
        let picked = build("w0-str-d3")
        XCTAssertEqual(picked.next?.session.id, "w0-str-d3")
        let marks = try XCTUnwrap(picked.days.first { $0.isToday }).marks
        XCTAssertEqual(marks.map(\.label), ["Hoje", "Hoje"], "both stay Hoje")
        XCTAssertEqual(marks.filter { $0.status == .next }.map(\.session.id), ["w0-str-d3"])
        XCTAssertEqual(build("w0-run-d5").next?.session.id, "w0-run-d3", "a session of another day is not a pick")
        let done = try today("double-day-strength-done")
        XCTAssertEqual(done.next?.session.id, "w0-run-d3")
        let afterDone = TodayContent.build(plan: try Repo.store.decode(PlanView.self, "double-day-strength-done-plan", at: "view"),
                                           logged: try Repo.store.decode(LoggedEntries.self, "double-day-strength-done-logged"), presentation: nil,
                                           weekPlan: nil, holdLayout: true, selected: "w0-str-d3") { _ in .startable }
        XCTAssertEqual(afterDone.next?.session.id, "w0-run-d3", "a pick already done gives way to the one left")
    }

    /// #192 A: the choice exists only with two or more sessions of today to do and nothing holding them; it says no order.
    func testTheChoiceExistsOnlyWhenTwoSessionsOfTodayAreOpen() throws {
        XCTAssertTrue(try today("double-day").choosing)
        XCTAssertFalse(try today("double-day-strength-done").choosing, "one left")
        let plan = try Repo.store.decode(PlanView.self, "double-day-plan", at: "view")
        let held = TodayContent.build(plan: plan, logged: nil, presentation: nil, weekPlan: nil, paused: true, holdLayout: true) { _ in .startable }
        XCTAssertFalse(held.choosing, "a hold or a host gate: nothing to pick")
        XCTAssertNil(held.next)
        let single = TodayContent.build(plan: try Repo.store.decode(PlanView.self, "13-plan-w1", at: "view"), logged: nil, presentation: nil,
                                        weekPlan: nil, holdLayout: true) { Scenario.today.startability(of: $0) }
        XCTAssertFalse(single.choosing, "one session today")
        let away = TodayContent.build(plan: plan, logged: nil, presentation: nil, weekPlan: nil, holdLayout: true, focus: "2026-10-31") { _ in .startable }
        XCTAssertFalse(away.choosing, "another day in focus")
        for key in ["today.pick.hint", "today.card.hint.pick", "today.card.hint.open"] {
            let t = L.t(key).lowercased()
            for w in ["primeiro", "próxim", "recomend", "manhã", "noite", "turno"] { XCTAssertFalse(t.contains(w), "\(key) says \(w)") }
        }
        XCTAssertEqual(L.t("today.pick.hint"), "Toque no outro treino para começar por ele.")
    }

    /// Visual #188 P2-A (`508:69`): one session of the double day done: "Força feita. Falta a corrida leve.", the body about what is left.
    func testTheHeroSaysWhatWasDoneAndWhatIsLeft() throws {
        let c = try today("double-day-strength-done")
        XCTAssertEqual(c.heroLead, "Força feita.")
        XCTAssertEqual(c.heroRest, "Falta a corrida leve.")
        XCTAssertEqual(c.body, "Corrida leve: 40 min em esforço de conversa.")
        XCTAssertFalse(c.body?.contains("Corpo inteiro") ?? true, "the body speaks of what is left")
        XCTAssertEqual(try today("double-day").heroLead, L.t("today.hero.two"), "nothing done: both, no order")
    }

    /// QRE #188 P2-1: the hint only when every session to choose from can start.
    func testThePickHintOnlyWhenBothCanStart() throws {
        let plan = try Repo.store.decode(PlanView.self, "double-day-plan", at: "view")
        func build(_ s: @escaping (PlannedSession) -> Startability) -> TodayContent {
            TodayContent.build(plan: plan, logged: nil, presentation: nil, weekPlan: nil, holdLayout: true, startability: s)
        }
        XCTAssertTrue(build { _ in .startable }.pickHint)
        let oneBlocked = build { $0.sport.raw == "STRENGTH" ? .notStartable(reason: .notExecutable) : .startable }
        XCTAssertTrue(oneBlocked.choosing, "the pick stays, so the start can say the strength is not open")
        XCTAssertFalse(oneBlocked.pickHint)
    }

    /// The start follows the pick only through the host's startability: a pick never makes a held session startable.
    func testThePickedSessionCarriesItsOwnStartability() throws {
        let plan = try Repo.store.decode(PlanView.self, "double-day-plan", at: "view")
        let c = TodayContent.build(plan: plan, logged: nil, presentation: nil, weekPlan: nil, holdLayout: true, selected: "w0-str-d3") {
            $0.sport.raw == "STRENGTH" ? .notStartable(reason: .notExecutable) : .startable
        }
        XCTAssertEqual(c.next?.session.id, "w0-str-d3")
        XCTAssertEqual(c.startability, .notStartable(reason: .notExecutable))
    }

    /// QRE #188 P2-1 on Plano (`509:115`): with both sessions of the double day open, neither is "Próxima"; once the strength is done, the
    /// run left is.
    func testPlanoTagsNoSessionOfAnOpenDoubleDayAsNext() throws {
        func summary(_ name: String) throws -> WeekSummary {
            let plan = try Repo.store.decode(PlanView.self, name + "-plan", at: "view")
            return WeekSummary(week: try XCTUnwrap(plan.week), logged: try Repo.store.decode(LoggedEntries.self, name + "-logged"), weekPlan: nil,
                               today: plan.today, currentIndex: plan.weekIndex)
        }
        func state(_ s: WeekSummary, _ id: String) -> WeekSummary.RowState? { s.days.flatMap(\.rows).first { $0.session.id == id }?.state }
        let open = try summary("double-day")
        XCTAssertEqual(open.days.flatMap(\.rows).filter { $0.state == .next }.count, 0)
        XCTAssertEqual(state(open, "w0-run-d3"), .planned)
        XCTAssertEqual(state(open, "w0-str-d3"), .planned)
        let after = try summary("double-day-strength-done")
        XCTAssertEqual(state(after, "w0-str-d3"), .done)
        XCTAssertEqual(state(after, "w0-run-d3"), .next)
    }

    private func assertNoSlot(_ texts: [String], file: StaticString = #filePath, line: UInt = #line) {
        for t in texts { for w in Self.slotWords { XCTAssertFalse(t.lowercased().contains(w), "\(t) names \(w)", file: file, line: line) } }
    }

    // MARK: The engine's shift negotiations never reach a screen (SSCTR condition on "" turns)

    private static let negotiationIds = ["SHARED_DAY_TURN_UNKNOWN", "BACK_TO_BACK_CONFIRMATION"]

    /// The boundary answers the app reads (plan, sessions, presentation, weekPlan, logged) do not carry them: checked on the real engine's
    /// answers for the double day (and in the replay, every answer of onboard/plan/sessions/presentation/status).
    func testTheBoundaryAnswersTheAppReadsCarryNoShiftNegotiation() throws {
        let dir = Repo.captures
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix("double-day") }
        XCTAssertEqual(files.count, 11)
        for f in files {
            let text = try String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8)
            for id in Self.negotiationIds + ["negotiation", "backToBackOrder"] { XCTAssertFalse(text.contains(id), "\(f) carries \(id)") }
            XCTAssertFalse(text.contains("\"turn\": \"AM\"") || text.contains("\"turn\": \"PM\""), "\(f) carries a shift")
        }
    }

    /// QRE #188 P3-1: the onboard answer with "" turns, as the app decodes it, is a plan created with no question and nothing missing.
    func testTheOnboardAnswerWithoutAShiftAsksNothing() throws {
        let a = try Repo.store.decode(BoundaryAnswer.self, "double-day-onboard")
        XCTAssertEqual(a.planOutcome, .planCreated)
        XCTAssertEqual(a.missingInputs ?? [], [])
        XCTAssertNil(a.view?.question)
        XCTAssertNil(a.view?.pending)
        XCTAssertEqual(a.warningSignScreen?.status.raw, "NOT_RAISED_BY_THIS_EXTENSION", "no screen raised by the enrolment")
    }

    /// And no screen could show them: no source of the app or of the shared types it decodes (not the requests it only encodes), and no copy, names a negotiation, the
    /// back-to-back order or a session's shift.
    func testNoScreenReadsANegotiationTheOrderOrTheShift() throws {
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        var swift = 0
        for dir in ["../../Sources/RepMileUI", "../../../CoachingPresentation/Sources"] {
        let root = here.appendingPathComponent(dir).standardized
        let e = try XCTUnwrap(FileManager.default.enumerator(atPath: root.path))
        while let f = e.nextObject() as? String {
            guard f.hasSuffix(".swift") || f.hasSuffix(".strings") else { continue }
            // CCP-ONB-1 (integration): the request types the app only encodes name the contract's optional order field and its hold code;
            // the app never sets them (`OnboardingDraft+Intake`), and nothing decoded for a screen carries them.
            if f.hasPrefix("CoachingPresentation/Requests/") { continue }
            let text = try String(contentsOf: root.appendingPathComponent(f), encoding: .utf8)
            if f.hasSuffix(".swift") { swift += 1 }
            for id in Self.negotiationIds + ["negotiation", "backToBackOrder", "sameTurnConfirmed", "runFirst"] {
                XCTAssertFalse(text.contains(id), "\(f) names \(id)")
            }
            XCTAssertNil(text.range(of: #"\.turn\b"#, options: .regularExpression), "\(f) reads a session's shift")
        }
        }
        XCTAssertGreaterThan(swift, 110, "the scan reached both source trees (101 + 12 today)")
    }
}
