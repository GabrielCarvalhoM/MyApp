import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #159 (sync C 4): start Monday 7 Dec 2026, a 10 km on Tuesday 5 Jan 2027 (29 days). The engine accepts plan lengths 4/8/12/16 only; the
/// shortest that holds the race is 8 weeks and the engine puts the race in week 5, planning POST_EVENT/NEXT_BLOCK after it (replay
/// `audits/v1-ios-swiftui-2026-11-26/results/i158-fixes/scratch/i159-weeks-to-race.mjs`, captures `race29-*`). "N semanas até lá" (04,
/// 08) and "N semanas até os 10 km" (31, 33) read the week that holds the race, never the plan's length.
@MainActor
final class WeeksToRaceTests: XCTestCase {
    /// Tuesday 1 Dec 2026 at noon: the plan starts on Monday 7 Dec.
    private let tuesday: () -> Date = { Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12)) ?? Date() }

    func testTheRaceWeekIsReadFromTheDates() {
        XCTAssertEqual(OnboardingDraft.raceWeek(start: "2026-12-07", race: "2027-01-05"), 5, "29 days: the race is in week 5")
        XCTAssertEqual(OnboardingDraft.raceWeek(start: "2026-10-26", race: "2026-12-20"), 8, "Lucas (Figma 04 \"8 semanas até lá\")")
        XCTAssertEqual(OnboardingDraft.raceWeek(start: "2026-12-07", race: "2026-12-14"), 2)
        XCTAssertEqual(OnboardingDraft.raceWeek(start: "2026-12-07", race: "2026-12-13"), 1)
        XCTAssertEqual(OnboardingDraft.raceWeek(start: "2026-12-07", race: "2027-03-28"), 16)
        XCTAssertNil(OnboardingDraft.raceWeek(start: "2026-12-07", race: "2026-12-06"), "before the start")
    }

    func testScreen04ReadsFiveWeeksWhileThePlanRequestsTheEnginesEight() {
        let m = OnboardingViewModel(writer: FixtureCoachingWriter(store: Repo.store), store: MemoryOnboardingStore(), athleteId: "i159", now: tuesday)
        XCTAssertNil(m.startDay)
        m.draft = OnboardingTests.lucas()
        m.draft.pickStart(.nextMonday, day: "2026-12-07")   // "Próxima segunda-feira" chosen on this Tuesday
        XCTAssertEqual(m.startDay, "2026-12-07")
        m.draft.raceDay = "2027-01-05"
        XCTAssertEqual(m.weeksToRace, 5, "04 / 08: \"5 semanas até lá\", not 8")
        XCTAssertEqual(m.planWeeks, 8, "the request: the shortest horizon the engine accepts for this race")
        m.draft.raceDay = "2027-04-20"   // #178: 112 days after the last start 11b offers (Tuesday 29 Dec)
        XCTAssertNil(m.weeksToRace, "a race beyond the longest plan has no weeks line (`838:3864` instead)")
        XCTAssertTrue(m.raceBeyondPlan)
    }

    func testScreen31ReadsTheEnginesRaceWeek() throws {
        let plan = try Repo.store.decode(PlanView.self, "race29-plan", at: "view")
        let weekPlan = try Repo.store.decode(WeekPlanProjection.self, "race29-week-plan")
        XCTAssertEqual(plan.weeks, 8, "the engine's horizon")
        XCTAssertEqual(weekPlan.weeks.first { $0.phase?.raw == "RACE_WEEK" }?.index, 4)
        let p = OnboardingPlanPreview(plan: plan, weekPlan: weekPlan, presentation: nil, race: .tenK, name: "")
        XCTAssertEqual(p.raceWeeks, 5)
        XCTAssertEqual(p.title, L.f("ob.ready.title.10K", "5"))
        XCTAssertEqual(p.weeks, 8)
        let period = try XCTUnwrap(p.period)
        XCTAssertTrue(period.contains(OBText.weekdayCommaDayMonth("2027-01-10")), "the period ends with the race week: \(period)")
        XCTAssertFalse(period.contains(OBText.weekdayCommaDayMonth("2027-01-31")), "never the horizon after the race: \(period)")
    }

    func testLucasStillReadsEight() throws {
        let p = OnboardingPlanPreview(plan: try Repo.store.decode(PlanView.self, "lucas-plan", at: "view"),
                                      weekPlan: try Repo.store.decode(WeekPlanProjection.self, "lucas-week-plan"), presentation: nil, race: .tenK, name: "")
        XCTAssertEqual(p.raceWeeks, 8)
        XCTAssertEqual(p.title, L.f("ob.ready.title.10K", "8"))
    }

    /// No race week from the engine: no number is drawn (never the plan's length in its place).
    func testNoRaceWeekNoNumber() throws {
        let plan = try Repo.store.decode(PlanView.self, "race29-plan", at: "view")
        let p = OnboardingPlanPreview(plan: plan, weekPlan: nil, presentation: nil, race: .tenK, name: "")
        XCTAssertNil(p.raceWeeks)
        XCTAssertNil(p.title)
    }
}
