import CoachingPresentation
import Foundation

/// #175 A: before the plan's first day (the one the athlete chose on 11b, #178) nothing of the plan can start. Pure, from the plan view only:
/// the plan has not started while its current week is week 1 and today is before that week's first day.
enum PlanStart {
    /// The plan's first day when `plan` has not started yet; nil once it has (or when the view does not say).
    static func notStarted(_ plan: PlanView?) -> String? {
        guard let plan, plan.weekIndex == 0, let start = plan.week?.startDate, plan.today < start else { return nil }
        return start
    }

    /// "Seu plano começa amanhã." / "Seu plano começa segunda, 7 dez." (`1791:4888`).
    static func sentence(start: String, today: String) -> String {
        TodayContent.isTomorrow(start, today: today) ? L.t("today.hero.beforeStart.tomorrow") : L.f("today.hero.beforeStart", day(start))
    }

    /// "segunda, 7 dez": the weekday as the canonical frames write it (no "-feira") and the short date.
    static func day(_ start: String) -> String {
        Fmt.weekdayName(start).replacingOccurrences(of: "-feira", with: "") + ", " + OBText.dayMonth(short: start)
    }
}
