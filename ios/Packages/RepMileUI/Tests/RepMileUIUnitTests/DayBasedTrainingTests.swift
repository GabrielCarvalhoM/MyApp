import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #147 B (Founder, comment 7328651234; SSCTR ruling r1 of 01/12): the athlete is never asked a shift or an order, none is sent, and no screen
/// names one. The engine plans by day from "" turns (replay `results/i147-i174-day-based/scratch/i147-turnless-replay.mjs`); captures
/// `double-day-*` are its real answers for Lucas on Thursday 29 Oct, his double day.
@MainActor
final class DayBasedTrainingTests: XCTestCase {
    private static let slotWords = ["manhã", "tarde", "noite", "morning", "evening", "mañana", "horário", "1º", "2º", "próxima", "depois", "primeiro"]

    // MARK: 09 Sua semana: days only

    func testTheWeekIsAnsweredWithDaysAloneAndNoShiftIsSent() throws {
        let d = OnboardingTests.lucas()
        XCTAssertTrue(d.answered(.week), "09 needs days, never a shift")
        let a = try OnboardingTests.answers(d, start: "2026-10-26", today: "2026-10-24")
        XCTAssertEqual(a.schedule.runTurn, "", "no shift invented (never AM/PM)")
        XCTAssertEqual(a.schedule.strengthTurn, "")
        XCTAssertEqual(OnboardingDraft.noShift, "")
    }

    /// A draft saved before #147 B (with the 09 chips answered) still opens; the old shift is dropped, never sent.
    func testADraftSavedWithAShiftStillOpensAndForgetsIt() throws {
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(OnboardingTests.lucas())) as! [String: Any]
        json["runTurn"] = "night"; json["strengthTurn"] = "morning"
        let d = try JSONDecoder().decode(OnboardingDraft.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(d, OnboardingTests.lucas())
        let a = try OnboardingTests.answers(d, start: "2026-10-26", today: "2026-10-24")
        XCTAssertEqual([a.schedule.runTurn, a.schedule.strengthTurn], ["", ""])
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
        XCTAssertEqual(files.count, 10)
        for f in files {
            let text = try String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8)
            for id in Self.negotiationIds + ["negotiation", "backToBackOrder"] { XCTAssertFalse(text.contains(id), "\(f) carries \(id)") }
            XCTAssertFalse(text.contains("\"turn\": \"AM\"") || text.contains("\"turn\": \"PM\""), "\(f) carries a shift")
        }
    }

    /// And no screen could show them: no source of the app, and no copy, names a negotiation, the back-to-back order or a session's shift.
    func testNoScreenReadsANegotiationTheOrderOrTheShift() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Sources/RepMileUI").standardized
        let e = try XCTUnwrap(FileManager.default.enumerator(atPath: root.path))
        var swift = 0
        while let f = e.nextObject() as? String {
            guard f.hasSuffix(".swift") || f.hasSuffix(".strings") else { continue }
            let text = try String(contentsOf: root.appendingPathComponent(f), encoding: .utf8)
            if f.hasSuffix(".swift") { swift += 1 }
            for id in Self.negotiationIds + ["negotiation", "backToBackOrder", "sameTurnConfirmed", "runFirst"] {
                XCTAssertFalse(text.contains(id), "\(f) names \(id)")
            }
            XCTAssertNil(text.range(of: #"\.turn\b"#, options: .regularExpression), "\(f) reads a session's shift")
        }
        XCTAssertGreaterThan(swift, 100, "the scan reached the sources")
    }
}
