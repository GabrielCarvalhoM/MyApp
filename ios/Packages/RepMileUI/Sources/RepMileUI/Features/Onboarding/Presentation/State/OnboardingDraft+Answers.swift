import CoachingPresentation
import Foundation

/// A decision still open between the Figma and the shared contract that keeps "Montar meu plano" from sending (spec §6). Nothing is sent
/// with a value the athlete did not give (CODE_AND_ARCHITECTURE §1, PRODUCT_SCOPE "Três autoridades"). #158: CCP-ONB-1 carries a single
/// sport, a plan without a race and the beginner who stopped (D05, D03, D12 lifted); only the contract's own hold remains (`IntakeHold`).
enum BuildHold: String, CaseIterable, Sendable {
    /// One item, "Gestação atual ou parto nos últimos 12 meses": never encoded as PREGNANCY or POSTPARTUM, either would be a false record
    /// (Founder #110). The contract holds it (`IntakeHold.specialPopulationNotStated`) unless a clinical sign is marked with it.
    case pregnancyCode = "D02"
}

enum IntakeBuild: Equatable, Sendable {
    case ready(OnboardingAnswers)
    case held([BuildHold])
    /// An answer the flow asks is missing (the view never lets this happen; the guard keeps it from sending).
    case incomplete
}

extension OnboardingDraft {
    /// The plan lengths the contract accepts (`OnboardingAnswers.weeks`).
    static let planLengths = [4, 8, 12, 16]

    /// Days between two plan-local days (`YYYY-MM-DD`), nil if either does not parse.
    static func days(from start: String, to end: String) -> Int? {
        guard let a = Fmt.day(start), let b = Fmt.day(end) else { return nil }
        return Int((b.timeIntervalSince(a) / 86_400).rounded())
    }

    /// With a race, the plan runs from the start to the race: the shortest accepted length that still holds the race day ("8 semanas até lá").
    /// nil when the race is before the start or beyond the longest plan (`838:3864` "Esta versão monta planos de até 16 semanas").
    static func planWeeks(start: String, race: String) -> Int? {
        guard let gap = days(from: start, to: race), gap >= 0 else { return nil }
        return planLengths.first { gap < $0 * 7 }
    }

    /// D04 A (`1491:8266`): a 5 km, 10 km or half marathon needs at least 7 days from the plan's start (the engine's
    /// `event.withinHorizonAndNotImmediate`; a marathon closer is the preparatory plan, never an error). Repeated here until the host gives
    /// the minimum and maximum race days (the frame's Dev Mode note; open item of #101).
    static let minimumDaysToRace = 7

    static func firstRaceDay(start: String) -> String? {
        guard let s = Fmt.day(start), let d = Fmt.calendar.date(byAdding: .day, value: minimumDaysToRace, to: s) else { return nil }
        return Fmt.dayString(d)
    }

    /// The last race day a plan from `start` can hold (`838:3864` "Escolha uma data até …").
    static func lastRaceDay(start: String) -> String? {
        guard let s = Fmt.day(start), let last = Fmt.calendar.date(byAdding: .day, value: (planLengths.last ?? 16) * 7 - 1, to: s) else { return nil }
        return Fmt.dayString(last)
    }

    /// The decisions that keep this draft from being sent: the contract's own hold on these answers (#158: never before the eligibility —
    /// a clinical sign marked always reaches the engine, CCP-ONB-1 §X.1).
    var holds: [BuildHold] {
        guard care.contains(.pregnancyOrPostpartum), !care.contains(where: \.isClinical) else { return [] }
        return [.pregnancyCode]
    }

    /// The six flags: "Nenhum destes" answers each one "não" and confirms the nonclinical statement. With an item marked, the marked flags are
    /// true and the others stay unanswered (nil, omitted): an unmarked box is never read as "não".
    var eligibility: EligibilityScreen {
        func flag(_ i: CareItem) -> Bool? { careNone ? false : (care.contains(i) ? true : nil) }
        return EligibilityScreen(status: careNone ? .nonclinicalConfirmed : nil, assessedAt: "", pain: flag(.pain), persistentPain: flag(.persistentPain),
                                 injury: flag(.injury), illness: flag(.illness), functionalLimitation: flag(.functionalLimitation), clinicalConcern: flag(.clinicalConcern))
    }

    /// 29: "Treino" is necessary (the plan is built only with it); the other two are the athlete's toggles, off until turned on.
    var consents: Consents { Consents(coaching: true, healthSignals: consentHealthSignals, learning: consentLearning) }
}
