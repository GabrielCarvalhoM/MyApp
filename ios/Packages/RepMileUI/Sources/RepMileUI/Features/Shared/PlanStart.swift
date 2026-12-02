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

    /// QRE #187 P2-A: "Algo mudou?" and "Não estou 100%" open before the plan's first day only through `PreStartSafetyGate` (#161); after
    /// the start, always. The one rule every route reads (Hoje's row and banners, the sheet's entry, the shell's sheets).
    static func changesOpen(_ plan: PlanView?, gateOpen: Bool = PreStartSafetyGate.isOpen) -> Bool { notStarted(plan) == nil || gateOpen }

    /// Where a "sim" goes outside Hoje (the unplanned run's report, the history correction; QRE #188 P1-1/P2-b, SSCTR_PRESTART_NOTICE C1–C8):
    /// "Não estou 100%" where it may open; before the plan's first day with the safety gate closed, the level the athlete's own answers reach
    /// (`PreStartSigns.Guidance`). One pure decision for both screens. TEMPORARY (C2): the pre-start branch goes once #161 is integrated
    /// and `PreStartSafetyGate` opens; then every "sim" opens "Não estou 100%" again.
    enum SignsRoute: Equatable { case notFeeling, preStart(PreStartSigns.Guidance) }
    /// `asked`: the five urgent lines are on screen (a "Sim" to the symptom question, or "Responder à triagem"); `signs`: their answers;
    /// `eligibilityFlag`: a flag of the eligibility screen answered "sim" with no engine route (C6, C8).
    static func signsRoute(_ plan: PlanView?, gateOpen: Bool = PreStartSafetyGate.isOpen, asked: Bool = false, signs: [String: Bool] = [:],
                           eligibilityFlag: Bool = false) -> SignsRoute {
        guard !changesOpen(plan, gateOpen: gateOpen) else { return .notFeeling }
        return .preStart(PreStartSigns.guidance(asked: asked, signs: signs, eligibilityFlag: eligibilityFlag))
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

/// #175 A, Founder (01/12): the safety path before the plan's first day ("Algo mudou antes de começar?" → "Não estou 100%") stays closed while
/// the engine answers a warning sign before week 1 with HOLD and no clinical route (#161, engine; QRE #187 P1-2). Switched on only once #161
/// is integrated. One constant; Debug UI tests may open it with `-preStartSafetyGate` to keep the path behind the gate tested.
enum PreStartSafetyGate {
    static let enabled = false

    static var isOpen: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-preStartSafetyGate") { return true }
        #endif
        return enabled
    }
}
