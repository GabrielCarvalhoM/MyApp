#if DEBUG
import CoachingPresentation
import XCTest
@testable import RepMileUI

/// #18: the Debug `-planStartToday` seam (`RepMileShell.Live.planStartsToday`) moves only the plan's first day: today instead of the next
/// Monday. The eligibility date and everything else read the same clock; without the seam the plan starts on the next Monday.
@MainActor
final class OnboardingPlanStartTests: XCTestCase {
    /// Tuesday 1 Dec 2026 at noon.
    private let tuesday: () -> Date = { Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12)) ?? Date() }

    private func vm(startsToday: Bool) -> OnboardingViewModel {
        let m = OnboardingViewModel(writer: FixtureCoachingWriter(store: Repo.store), store: MemoryOnboardingStore(), athleteId: "i18-athlete", now: tuesday)
        m.startsToday = startsToday
        return m
    }

    func testWithoutTheSeamThePlanStartsOnTheNextMonday() {
        let m = vm(startsToday: false)
        XCTAssertEqual(m.startDay, "2026-12-07")
        XCTAssertEqual(m.today, "2026-12-01")
    }

    func testWithTheSeamThePlanStartsToday() {
        let m = vm(startsToday: true)
        XCTAssertEqual(m.startDay, "2026-12-01")
        XCTAssertEqual(m.today, "2026-12-01", "the eligibility date is unchanged")
        m.draft = OnboardingTests.lucas()
        m.draft.raceDay = "2026-12-05"
        XCTAssertTrue(m.raceTooClose, "D04: a race under 7 days from today's start is still refused")
    }
}
#endif
