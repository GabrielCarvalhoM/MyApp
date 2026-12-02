import CoachingPresentation
import XCTest
@testable import RepMileUI

/// A writer that keeps the intake it was sent (and answers nothing: the fixture's honest failure).
final class CapturingOnboardWriter: CoachingWriting, @unchecked Sendable {
    private(set) var sent: [OnboardingAnswers] = []
    private var none: WriteOutcome { WriteOutcome(answer: FixtureCoachingWriter.unavailable, kept: [], notKept: []) }
    func onboard(_ answers: OnboardingAnswers, consents: Consents) async -> WriteOutcome { sent.append(answers); return none }
    func restart(_ answers: OnboardingAnswers) async -> WriteOutcome { none }
    func submit(_ review: ReviewRequest) async -> WriteOutcome { none }
    func accept(decisionId: String) async -> WriteOutcome { none }
    func decline(decisionId: String) async -> WriteOutcome { none }
    func setHeartRateProfile(_ profile: HeartRateProfileRequest) async -> Result<HeartRateProfileAnswer, BoundaryError> { .failure(BoundaryError(code: "UNUSED")) }
    func eraseHeartRateProfile() async -> Result<HeartRateProfileAnswer, BoundaryError> { .failure(BoundaryError(code: "UNUSED")) }
    func setConsent(_ purpose: ConsentPurpose, granted: Bool) async -> WriteOutcome { none }
    func eraseHealthFacts(eventIds: [String]) async -> WriteOutcome { none }
    func eraseAccount() async -> WriteOutcome { none }
    func acknowledgeRecordLoss() async -> WriteOutcome { none }
}

/// #178 (Founder A, 01/12): 11b "Quando você quer começar?" — Hoje, Próxima segunda-feira or a day picked on the calendar (today to +28),
/// nothing preselected, every start compatible with the race and the engine's limits (`r6-intake.mjs`), and the chosen day is the plan's
/// first day sent to the engine, with the athlete's weekdays counted from it (replay `i178-start-date-replay.mjs`).
@MainActor
final class OnboardingStartTests: XCTestCase {
    /// Tuesday 1 Dec 2026 at noon (the Founder's test day).
    private let tuesday: () -> Date = { Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12)) ?? Date() }

    private func vm(_ writer: CoachingWriting = FixtureCoachingWriter(store: Repo.store), store: OnboardingStoring = MemoryOnboardingStore(),
                    now: @escaping () -> Date) -> OnboardingViewModel {
        OnboardingViewModel(writer: writer, store: store, athleteId: "i178-athlete", now: now)
    }
    /// Lucas with a 10 km on Sunday 14 Feb 2027 and no start chosen yet.
    private func lucas() -> OnboardingDraft { var d = OnboardingTests.lucas(); d.raceDay = "2027-02-14"; d.startChoice = nil; d.startDayChosen = nil; return d }

    func testElevenBComesAfterDurationAndNothingIsPreselected() {
        let m = vm(now: tuesday); m.draft = lucas()
        let f = m.flow
        XCTAssertEqual(f[f.firstIndex(of: .duration)! + 1], .startDate)
        XCTAssertEqual(OnboardingStep.startDate.stage, 2)
        m.walk(to: .startDate)
        XCTAssertNil(m.draft.startChoice)
        XCTAssertNil(m.startDay)
        XCTAssertFalse(m.canContinue, "no choice, no Continuar")
        m.next()
        XCTAssertEqual(m.step, .startDate)
        m.chooseStart(.today)
        XCTAssertTrue(m.canContinue)
        m.next()
        XCTAssertEqual(m.step, .strengthPlace)
    }

    func testTheThreeChoicesNameTheirDays() {
        let m = vm(now: tuesday); m.draft = lucas()
        m.walk(to: .startDate)
        XCTAssertEqual(m.startOptions.map(\.choice), [.today, .nextMonday, .custom])
        XCTAssertEqual(m.startOptions.map(\.day), ["2026-12-01", "2026-12-07", nil])
        XCTAssertTrue(m.startOptions.allSatisfy(\.available))
        m.chooseStart(.today); XCTAssertEqual(m.startDay, "2026-12-01")
        m.chooseStart(.nextMonday); XCTAssertEqual(m.startDay, "2026-12-07")
        m.chooseStart(.custom)
        XCTAssertNil(m.startDay, "Escolher data waits for a day")
        XCTAssertFalse(m.canContinue)
        m.pickStartDay("2026-12-03")
        XCTAssertEqual(m.startDay, "2026-12-03")
        XCTAssertTrue(m.canContinue)
        m.chooseStart(.today)
        XCTAssertEqual(m.draft.startDayChosen, "2026-12-01", "QRE #187 P2-3: the concrete day is kept for every choice")
    }

    func testOnAMondayTheNextMondayIsAWeekLater() {
        XCTAssertEqual(OnboardingDraft.nextMonday(after: "2026-12-07"), "2026-12-14")
        XCTAssertEqual(OnboardingDraft.nextMonday(after: "2026-12-06"), "2026-12-07")
        XCTAssertEqual(OnboardingDraft.nextMonday(after: "2026-12-31"), "2027-01-04", "year turn")
    }

    func testTheCalendarOffersTodayToTwentyEightDaysAhead() {
        let m = vm(now: tuesday); m.draft = lucas()
        m.walk(to: .startDate)
        XCTAssertEqual(m.startWindow.first, "2026-12-01")
        XCTAssertEqual(m.startWindow.last, "2026-12-29")
        XCTAssertEqual(m.startWindow.count, 29)
        m.chooseStart(.custom)
        m.pickStartDay("2026-11-30"); XCTAssertNil(m.draft.startDayChosen, "the past cannot be picked")
        m.pickStartDay("2026-12-30"); XCTAssertNil(m.draft.startDayChosen, "beyond +28 cannot be picked")
        XCTAssertEqual(m.draft.startIssue("2026-11-30", today: "2026-12-01"), .past)
        XCTAssertEqual(m.draft.startIssue("2026-12-30", today: "2026-12-01"), .beyondWindow)
    }

    /// The engine's limits (`r6-intake.mjs`): a 10 km at least 7 days after the start and inside 16 weeks; never a start on or after the race.
    func testTheStartsTheRaceAccepts() {
        let m = vm(now: tuesday); m.draft = lucas()
        m.draft.raceDay = "2026-12-10"   // a 10 km 9 days ahead
        m.walk(to: .startDate)
        XCTAssertFalse(m.raceTooClose, "from today it fits")
        XCTAssertEqual(m.startOptions.map(\.available), [true, false, true], "Monday 7 is 3 days before the race")
        XCTAssertEqual(m.startOptions[1].issue, .raceTooClose)
        XCTAssertEqual(m.startWindow, ["2026-12-01", "2026-12-02", "2026-12-03"])
        m.chooseStart(.nextMonday)
        XCTAssertNil(m.draft.startChoice, "an unavailable row cannot be chosen")
        // The marathon exception (D04): closer than 7 days is the preparatory plan, but never a start on the race day.
        m.draft.choose(aim: .race(.marathon)); m.draft.raceDay = "2026-12-10"
        XCTAssertNil(m.draft.startIssue("2026-12-07", today: "2026-12-01"))
        XCTAssertEqual(m.draft.startIssue("2026-12-10", today: "2026-12-01"), .raceTooClose)
    }

    func testARaceTooCloseEvenFromTodayIsStoppedOn04() {
        let m = vm(now: tuesday); m.draft = lucas()
        m.draft.raceDay = "2026-12-05"
        XCTAssertTrue(m.raceTooClose)
        XCTAssertTrue(m.raceDateProblem)
        XCTAssertTrue(m.startWindow.isEmpty)
        XCTAssertEqual(m.startOptions.map(\.available), [false, false, false])
    }

    /// 04 and 08 read the weeks from the chosen start; before 11b, from the earliest start that holds the race.
    func testWeeksToTheRaceFollowTheChosenStart() {
        let m = vm(now: tuesday); m.draft = lucas()
        XCTAssertEqual(m.weeksToRace, 11, "from today: 75 days, the race in week 11")
        m.draft.pickStart(.nextMonday, day: "2026-12-07")
        XCTAssertEqual(m.weeksToRace, 10, "from Monday 7: 69 days, week 10")
        XCTAssertEqual(m.planWeeks, 12)
    }

    /// The engine dates a session `startDate + week × 7 + day`: the athlete's weekdays are sent counted from the start.
    func testTheScheduleIsCountedFromTheStart() throws {
        XCTAssertEqual(OnboardingDraft.weekday("2026-12-01"), 1, "Tuesday")
        XCTAssertEqual(OnboardingDraft.engineDay(1, start: "2026-12-01"), 0, "Tuesday is the first day of a Tuesday start")
        XCTAssertEqual(OnboardingDraft.engineDay(0, start: "2026-12-01"), 6, "Monday is its last")
        XCTAssertEqual(OnboardingDraft.engineDay(5, start: "2026-12-07"), 5, "a Monday start changes nothing")
        guard case .ready(let a) = lucas().build(athleteId: "a", today: "2026-12-01", startDate: "2026-12-01") else { return XCTFail("not built") }
        // Lucas: runs Tue Thu Sat Sun [1,3,5,6], strength Mon Wed Thu [0,2,3], long run Saturday (5).
        XCTAssertEqual(a.startDate, "2026-12-01")
        XCTAssertEqual(a.schedule.runDays, [0, 2, 4, 5])
        XCTAssertEqual(a.schedule.strengthDays, [1, 2, 6])
        XCTAssertEqual(a.schedule.longRunDay, 4)
        guard case .ready(let monday) = lucas().build(athleteId: "a", today: "2026-12-01", startDate: "2026-12-07") else { return XCTFail("not built") }
        XCTAssertEqual(monday.schedule.runDays, [1, 3, 5, 6])
        XCTAssertEqual(monday.schedule.strengthDays, [0, 2, 3])
        XCTAssertEqual(monday.schedule.longRunDay, 5)
    }

    func testTheChosenDayIsThePlansFirstDaySentOnce() async {
        for (choice, day, expected) in [(StartChoice.today, nil, "2026-12-01"), (.nextMonday, nil, "2026-12-07"), (.custom, "2026-12-17", "2026-12-17")] {
            let w = CapturingOnboardWriter()
            let m = vm(w, now: tuesday); m.draft = lucas()
            m.walk(to: .startDate); m.chooseStart(choice); if let day { m.pickStartDay(day) }
            m.walk(to: .dataUse)
            XCTAssertTrue(m.buildable)
            await m.submit()
            XCTAssertEqual(w.sent.map(\.startDate), [expected], "\(choice)")
            XCTAssertEqual(w.sent.first?.athlete.eligibility.assessedAt, "2026-12-01", "the screen is still dated today")
        }
    }

    /// A picked day resumed after it passed is never sent: 29 says why and "Revisar resposta" opens 11b, then comes back to 29.
    func testAStalePickedDayIsReviewedOn11b() async {
        let store = MemoryOnboardingStore(), w = CapturingOnboardWriter()
        var d = lucas(); d.pickStart(.custom, day: "2026-11-27")
        store.save(OnboardingSaved(draft: d, step: .dataUse, profile: nil))
        let m = vm(w, store: store, now: tuesday)
        m.resumeWhereStopped()
        XCTAssertEqual(m.startIssue, .past)
        XCTAssertEqual(m.heldReason, .startDate)
        XCTAssertFalse(m.canContinue)
        await m.submit()
        XCTAssertTrue(w.sent.isEmpty, "nothing is sent")
        m.reviewHeld()
        XCTAssertEqual(m.step, .startDate)
        XCTAssertEqual(m.returnTo, .dataUse)
        m.pickStartDay("2026-12-02")
        m.next()
        XCTAssertEqual(m.step, .dataUse, "straight back to 29")
        XCTAssertNil(m.heldReason)
    }

    /// A race changed on 04 after the start was chosen: if the start no longer fits, 11b is asked again on the way back to 29.
    func testANewRaceAsksTheStartAgainOnTheWayBack() {
        let m = vm(now: tuesday); m.draft = lucas(); m.draft.pickStart(.nextMonday, day: "2026-12-07")
        m.walk(to: .dataUse)
        m.draft.raceDay = "2026-12-10"   // Monday 7 is now 3 days before the race
        XCTAssertEqual(m.heldReason, .startDate)
        m.reviewHeld()
        XCTAssertEqual(m.step, .startDate)
        XCTAssertFalse(m.canContinue)
        m.chooseStart(.today)
        m.next()
        XCTAssertEqual(m.step, .dataUse)
    }

    /// QRE #187 P2-3: the day is kept as chosen. "Hoje" chosen on Tuesday and sent on Wednesday has passed: never moved to Wednesday,
    /// the send goes back to 11b; 29 names the chosen day while it holds.
    func testAChosenDayIsKeptAndAskedAgainOnceItPassed() async {
        var clock = tuesday()
        let w = CapturingOnboardWriter()
        let m = vm(w, now: { clock }); m.draft = lucas()
        m.walk(to: .startDate); m.chooseStart(.today)
        m.walk(to: .dataUse)
        XCTAssertEqual(m.startDay, "2026-12-01")
        XCTAssertNil(m.heldReason)
        clock = clock.addingTimeInterval(86_400)
        XCTAssertEqual(m.startDay, "2026-12-01", "never re-read from the new today")
        XCTAssertEqual(m.startIssue, .past)
        XCTAssertEqual(m.heldReason, .startDate)
        await m.submit()
        XCTAssertTrue(w.sent.isEmpty, "nothing sent")
        XCTAssertEqual(m.step, .startDate, "back to 11b")
        XCTAssertEqual(m.returnTo, .dataUse)
        m.chooseStart(.today)
        XCTAssertEqual(m.startDay, "2026-12-02")
        m.next()
        XCTAssertEqual(m.step, .dataUse)
    }

    /// QRE #187 P3-4: a race beyond 16 weeks even from the last start empties the calendar for that reason, never "perto demais".
    func testAnEmptyWindowSaysWhy() {
        let m = vm(now: tuesday); m.draft = lucas()
        m.draft.raceDay = "2027-04-20"   // 112 days after Tuesday 29 Dec
        XCTAssertTrue(m.startWindow.isEmpty)
        XCTAssertEqual(m.startOptions.last?.issue, .raceBeyondPlan)
        m.draft.raceDay = "2026-12-05"
        XCTAssertEqual(m.startOptions.last?.issue, .raceTooClose)
    }

    /// QRE #187 P3-3: a draft saved before 11b existed (no start keys) decodes, and 29 asks for the start instead of calling it stale.
    func testADraftFromBefore11bAsksForTheStart() throws {
        let saved = OnboardingSaved(draft: lucas(), step: .dataUse, profile: nil)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
        var draft = try XCTUnwrap(json["draft"] as? [String: Any])
        draft["startChoice"] = nil; draft["startDayChosen"] = nil
        XCTAssertNil(draft["startChoice"]); json["draft"] = draft
        let old = try JSONDecoder().decode(OnboardingSaved.self, from: JSONSerialization.data(withJSONObject: json))
        let store = MemoryOnboardingStore(); store.save(old)
        let m = vm(store: store, now: tuesday)
        m.resumeWhereStopped()
        XCTAssertEqual(m.heldReason, .startMissing)
        XCTAssertEqual(OnboardingFormView.heldText(.startMissing), L.t("ob.startDate.held.missing"))
        XCTAssertNotEqual(OnboardingFormView.heldText(.startMissing), L.t("ob.startDate.held"), "never \"não vale mais\" for a start never chosen")
        m.reviewHeld()
        XCTAssertEqual(m.step, .startDate)
    }

    /// 31/34: the strip is Monday first, so a session sits on its own weekday whatever the start (real engine, `Captures/i178-thu-*`).
    func testThePlanPreviewDrawsTheRealWeekdays() throws {
        for name in ["i178-today", "i178-thu"] {
            let plan = try Repo.store.decode(PlanView.self, name + "-plan", at: "view")
            let weekPlan = try Repo.store.decode(WeekPlanProjection.self, name + "-week-plan")
            let p = OnboardingPlanPreview(plan: plan, weekPlan: weekPlan, presentation: nil, race: .tenK, name: "")
            XCTAssertEqual(p.runDays, [1, 3, 5, 6], name)
            XCTAssertEqual(p.strengthDays, [0, 2, 3], name)
            XCTAssertEqual(p.longRunDay, 5, name)
        }
        let thu = try Repo.store.decode(PlanView.self, "i178-thu-plan", at: "view")
        XCTAssertEqual(OnboardingPlanPreview(plan: thu, weekPlan: nil, presentation: nil, race: .tenK, name: "").weekRange,
                       L.f("ob.firstWeek.eyebrow", OBText.dayMonth(short: "2026-12-03"), OBText.dayMonth(short: "2026-12-09")))
    }
}
