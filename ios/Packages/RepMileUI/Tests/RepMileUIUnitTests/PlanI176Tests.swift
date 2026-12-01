import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #176 (Founder's iPhone test, 01/12): the Plano ring has one strength block per session; the Fases tab (Figma 30 `596:2125`) and the
/// Mês note and card (`596:1403`, `596:1812`) are built from the engine's captures only. Absent data stays absent.
final class PlanI176Tests: XCTestCase {
    private let plan = try! Repo.store.decode(PlanView.self, "13-plan-w1", at: "view")                // today 2026-11-22 (Sunday), week 0 of 12
    private let sessions = try! Repo.store.decode([Week].self, "03-sessions", at: "weeks")          // 12 weeks from 2026-11-16; 10K on 2027-02-07
    private let entries = try! Repo.store.decode(WeekPlanProjection.self, "P-week-plan").weeks
    private func logged(_ name: String) -> LoggedEntries { try! Repo.store.decode(LoggedEntries.self, name) }
    private var weeks: [Week] {
        var w = sessions
        if let cw = plan.week, let i = w.firstIndex(where: { $0.index == cw.index }) { w[i] = cw }
        return w
    }

    // MARK: ring

    func testOneStrengthBlockPerSessionWithTheFigmaGap() {
        XCTAssertEqual(DoubleLaneRing.blocks(count: 0), [], "no strength session, no block: the bare lane")
        XCTAssertEqual(DoubleLaneRing.blocks(count: 1).map { [$0.from, $0.to] }, [[0, 1]], "one session fills the lane")
        let three = DoubleLaneRing.blocks(count: 3)
        XCTAssertEqual(three.count, 3, "three sessions → three blocks (#176), never ~12")
        let gap = DoubleLaneRing.blockGap / DoubleLaneRing.innerPerimeter
        for (i, b) in three.enumerated() {
            XCTAssertEqual(b.from, CGFloat(i) / 3 + gap / 2, accuracy: 1e-9)
            XCTAssertEqual(b.to, CGFloat(i + 1) / 3 - gap / 2, accuracy: 1e-9)
        }
        XCTAssertEqual((three[1].from - three[0].to) * DoubleLaneRing.innerPerimeter, 10, accuracy: 1e-6, "≈ 10 pt between blocks (`509:151`)")
        XCTAssertEqual(DoubleLaneRing.blocks(count: 5).count, 5)
    }

    // MARK: Fases

    private func phases(_ loggedName: String = "P-logged-after-w0", today: String? = nil, index: Int? = nil) -> PlanPhasesModel {
        PlanPhasesModel(weeks: weeks, weekPlan: entries, logged: logged(loggedName), today: today ?? plan.today, currentIndex: index ?? plan.weekIndex,
                        totalWeeks: plan.weeks)
    }

    func testTheHeaderSaysTheRaceTheWeeksThePhasesAndWhereTheAthleteIs() {
        let m = phases()
        XCTAssertEqual(m.raceEyebrow, "Prova de 10 km · dom 7 fev")
        XCTAssertEqual(m.headlineLead, "12 semanas, 6 fases.")
        XCTAssertEqual(m.headlineRest, "Você está na primeira semana.")
        XCTAssertEqual(m.intro, "Começou em 16 de novembro. Hoje, domingo 22 nov: semana 1, Base. Faltam 77 dias para a prova.")
    }

    func testBeforeThePlanStartsNothingSaysTheAthleteIsInAWeek() {
        let m = phases(today: "2026-11-14", index: 0)
        XCTAssertNil(m.headlineRest)
        XCTAssertTrue(m.intro.hasPrefix("Começa em 16 de novembro."), m.intro)
        XCTAssertFalse(m.intro.contains("Hoje,"))
    }

    func testSectionsFollowThePlansPhasesInOrderWithTheRaceInItsWeek() {
        let m = phases()
        XCTAssertEqual(m.sections.map(\.name), ["Base", "Construção", "Consolidação", "Construção", "Específico", "Polimento", "Semana da prova"])
        XCTAssertEqual(m.sections.map(\.weeks.count), [1, 3, 1, 2, 3, 1, 1])
        XCTAssertEqual(m.sections[1].eyebrow, "Semanas 2 a 4 · 23 nov a 13 dez")
        XCTAssertEqual(m.sections[0].eyebrow, "Semana 1 · 16 a 22 nov")
        XCTAssertTrue(m.sections[0].current)
        XCTAssertFalse(m.sections[1].current)
        // The Figma describes Construção, Específico, Polimento and Semana da prova; Base and Consolidação get no invented line.
        XCTAssertNil(m.sections[0].about)
        XCTAssertNil(m.sections[2].about)
        XCTAssertEqual(m.sections[1].about, "Construir resistência aeróbia e força, um passo de progressão por vez.")
        XCTAssertEqual(m.sections.compactMap(\.race).count, 1)
        XCTAssertEqual(m.sections.last?.race, PlanPhasesModel.Race(day: "7", title: "Prova de 10 km", detail: "Domingo", weekIndex: 11))
    }

    func testWeekRowsCarryThePlansFiguresAndTheirState() {
        let m = phases()
        let w0 = m.sections[0].weeks[0]
        XCTAssertEqual(w0.label, "S1")
        XCTAssertEqual(w0.range, "16 a 22 nov")
        XCTAssertEqual(w0.state, .current)
        XCTAssertEqual(w0.detail, "200 min de corrida · 54 min de força", "the week in course without intervals: planned minutes per sport")
        let w3 = m.sections[1].weeks[2]
        XCTAssertEqual(w3.state, .provisional)
        XCTAssertTrue(w3.detail.hasPrefix("199 min · limiar controlado 3 × 5 min"), w3.detail)
        XCTAssertEqual(m.sections[3].weeks[0].range, "21 a 27 dez")
        XCTAssertEqual(m.sections[3].weeks[1].range, "28 dez a 3 jan", "across two months")
    }

    func testAPastWeekIsCheckedOnlyWhenTheRecordKeepsEverySessionDone() {
        // Seen from week 1: week 0 is past; with a not-done row it is past, never complete.
        let notAll = phases(today: "2026-11-25", index: 1).sections[0].weeks[0]
        XCTAssertEqual(notAll.state, .past)
        XCTAssertEqual(notAll.run, .planned, "one run was not done: the run mark stays outlined")
        XCTAssertEqual(notAll.strength, .done)
    }

    // MARK: Mês

    private func notes(offset: Int, logged loggedName: String = "P-logged-after-w0") -> PlanMonthNotes {
        let m = PlanMonthModel(weeks: weeks, today: plan.today, weekPlan: entries, offset: offset)
        return PlanMonthNotes(weeks: weeks, weekPlan: entries, logged: logged(loggedName), today: plan.today, currentIndex: plan.weekIndex,
                              isInMonth: m.isInMonth)
    }

    func testTheMonthInCourseSaysWhichWeeksAreProvisionalAndWhatWasDoneSoFar() {
        let n = notes(offset: 0)
        XCTAssertEqual(n.note, "Semanas 2 a 3 são provisórias: cada uma se confirma na virada, pela revisão de domingo.")
        XCTAssertEqual(n.card?.label, "No plano até hoje")
        // Due so far: Monday to Saturday's five sessions and today's long run, already done; the record keeps five done.
        XCTAssertEqual(n.card?.title, "5 de 6 sessões feitas")
        XCTAssertEqual(n.card?.body?.hasPrefix("Corrida: 160 de 200 min previstos. Força: 54 de 54 min."), true, n.card?.body ?? "nil")
        XCTAssertEqual(n.card?.body?.contains("Nenhuma sessão ficou por fazer"), false, "a not-done run: never 'nothing left'")
    }

    func testTheRaceMonthSaysTheRaceDayAndTheDaysLeft() {
        let feb = notes(offset: 3)
        XCTAssertEqual(feb.note, "Domingo 7: prova de 10 km. Depois da prova nada é marcado sozinho; o treinador propõe o próximo passo.")
        XCTAssertEqual(feb.card?.label, "Rumo à prova")
        XCTAssertEqual(feb.card?.title, "Faltam 77 dias")
        XCTAssertEqual(feb.card?.body, "As três últimas semanas reduzem o volume aos poucos: 213, 151 e 65 minutos de corrida.")
    }

    func testAMonthAheadWithoutTheRaceHasNoCard() {
        let jan = notes(offset: 2)
        XCTAssertNil(jan.card)
        XCTAssertEqual(jan.note, "Semanas 7 a 11 são provisórias: cada uma se confirma na virada, pela revisão de domingo.")
    }
}
