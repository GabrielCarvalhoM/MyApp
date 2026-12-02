import CoachingPresentation
import Foundation

/// A decision still open between the Figma and the shared contract that keeps "Montar meu plano" from sending (spec §6). Nothing is sent
/// with a value the athlete did not give (CODE_AND_ARCHITECTURE §1, PRODUCT_SCOPE "Três autoridades").
enum BuildHold: String, CaseIterable, Sendable {
    /// "Só corrida" / "Só força": the contract requires the other sport's minutes and long-run day.
    case singleSport = "D05"
    /// No race: the Figma never asks the plan length; the contract requires `weeks`.
    case noRaceWeeks = "D03"
    /// 21 iniciante "Já corri e parei" with 1–3 days in 21b: minutes and the longest run are unknown and the contract requires them (SSCTR
    /// 27/11: never zero-filled).
    case beginnerRecent = "D12"
    /// One item, "Gestação atual ou parto nos últimos 12 meses": never encoded as PREGNANCY or POSTPARTUM, either would be a false record
    /// (Founder #110). Held until CCP-ONB-1 (#109) carries a combined or unspecified condition.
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

    /// The plan length the request carries with a race: the shortest length the engine accepts whose horizon holds the race day
    /// (`r6-intake.mjs`: weeks 4/8/12/16 and the event before `weeks × 7` days). It is the engine's horizon, not the weeks to the race: the
    /// engine plans the weeks after the race itself (POST_EVENT, NEXT_BLOCK; replay `results/i158-fixes/scratch/i159-weeks-to-race.mjs`),
    /// so no text reads it as "semanas até lá" (#159). nil when the race is before the start or beyond the longest plan (`838:3864`).
    static func planWeeks(start: String, race: String) -> Int? {
        guard let gap = days(from: start, to: race), gap >= 0 else { return nil }
        return planLengths.first { gap < $0 * 7 }
    }

    /// #159: the week of the plan that holds the race, counted from the start (1 = the first week): "N semanas até lá" (04, 08). A calendar
    /// reading of the two days; the replay shows the engine's RACE_WEEK is this week for every gap (`i159-weeks-to-race.mjs`).
    static func raceWeek(start: String, race: String) -> Int? {
        guard let gap = days(from: start, to: race), gap >= 0 else { return nil }
        return gap / 7 + 1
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

    /// The decisions that keep this draft from being sent, in the order of the flow.
    var holds: [BuildHold] {
        var h: [BuildHold] = []
        if train != .both { h.append(.singleSport) }
        if runs, runAim?.race == nil { h.append(.noRaceWeeks) }
        if runAim == .noRace(.startRunning), runStart == .stopped, let r = recentRunDaysChoice, r != .none { h.append(.beginnerRecent) }
        if care.contains(.pregnancyOrPostpartum) { h.append(.pregnancyCode) }
        return h
    }

    /// The six flags: "Nenhum destes" answers each one "não" and confirms the nonclinical statement. With an item marked, the marked flags are
    /// true and the others stay unanswered (nil, omitted): an unmarked box is never read as "não".
    var eligibility: EligibilityScreen {
        func flag(_ i: CareItem) -> Bool? { careNone ? false : (care.contains(i) ? true : nil) }
        return EligibilityScreen(status: careNone ? .nonclinicalConfirmed : nil, assessedAt: "", pain: flag(.pain), persistentPain: flag(.persistentPain),
                                 injury: flag(.injury), illness: flag(.illness), functionalLimitation: flag(.functionalLimitation), clinicalConcern: flag(.clinicalConcern))
    }

    /// SSCTR 27/11 (D12, D13): "Nunca corri" and "Já corri e parei" send 0 (never the past months); otherwise the band of 22.
    var runTrainingMonths: Int? {
        guard runAim == .noRace(.startRunning) else { return runBand?.months }
        switch runStart {
        case .never, .stopped: return 0
        case .current: return runBand?.months
        case nil: return nil
        }
    }

    /// The last four weeks. Strength days come from 25 ("Nunca treinei" is zero days, the athlete's own answer). Running: "Nunca corri" is
    /// zero (true facts); "Já corri e parei" sends the days of 21b, and zero minutes only with "Nenhum"; everyone else the counters of 21.
    var recent: RecentTraining? {
        let strengthDaysPerWeek = strengthBand == .never ? 0 : recentStrengthDays
        guard let strengthDaysPerWeek else { return nil }
        func with(_ d: Int, _ m: Int, _ l: Int) -> RecentTraining {
            RecentTraining(strengthDaysPerWeek: strengthDaysPerWeek, runDaysPerWeek: d, runMinutesPerWeek: m, longestRunMinutes: l)
        }
        if runAim == .noRace(.startRunning) {
            switch runStart {
            case .never: return with(0, 0, 0)
            case .stopped: return recentRunDaysChoice == RecentRunDays.none ? with(0, 0, 0) : nil
            case .current, nil: break
            }
        }
        guard let d = recentRunDays, let m = recentRunMinutes, let l = longestRunMinutes else { return nil }
        return with(d, m, l)
    }

    var anchors: [PerformanceAnchor]? {
        // "Nunca corri" is not asked for a result (23 is not in its flow): no anchor, truthfully.
        guard hasResult == true else { return hasResult == false || runStart == .never ? [] : nil }
        guard let d = resultDistance, let total = resultTotalSeconds, let day = resultDay, let measure = resultMeasure,
              let effort = resultEffort, let tolerated = resultTolerated else { return nil }
        // Founder #120 item 10 B: a "Teste" whose method the contract cannot carry calibrates nothing. It is not sent (no MANUAL default,
        // SSCTR on CCP-ONB-1) and stays in the local profile; the onboarding is not held.
        guard let kind = measure.kind else { return [] }
        return [PerformanceAnchor(kind: kind, distance: d.rawValue, seconds: Double(total), date: day, measurement: measure.measurement,
                                  rpe: Double(effort), tolerated: tolerated)]
    }

    /// #147 B (Founder, Day-Based Training): the athlete is never asked a shift, so none is sent. The frozen contract still requires the two
    /// strings (`TrainingSchedule.runTurn/strengthTurn`); the engine reads any value other than AM/PM as unknown (`r6-intake.mjs` `turn`), the
    /// same as an absent field, and plans by day (replay `results/i147-i174-day-based/scratch/i147-turnless-replay.mjs`). Never "AM" or "PM":
    /// that would invent a shift (SSCTR accepted "" as the interim state until the D2 amendment).
    static let noShift = ""

    /// The shared request, or why it cannot be sent. `today` dates the eligibility answer; `startDate` is the plan's first day, the one the
    /// athlete chose on 11b (#178). The weekdays are sent as the engine counts them, from that day (`engineDay`).
    func build(athleteId: String, today: String, startDate: String) -> IntakeBuild {
        let h = holds
        if !h.isEmpty { return .held(h) }
        // Today only a race reaches here (D03 and D05 hold the rest): the weeks come from the race day.
        guard train == .both, let aim = runAim, let race = aim.race, let raceDay, let weeks = Self.planWeeks(start: startDate, race: raceDay),
              let strengthAim, let age, let runMinutes, let longRunMinutes, let strengthMinutes, let longRunDay,
              let equipment = equipmentCodes, let runMonths = runTrainingMonths, let strengthBand, let recent, let anchors,
              careNone || !care.isEmpty else { return .incomplete }
        var e = eligibility; e.assessedAt = today
        let athlete = AthleteIntake(id: athleteId, ageYears: age, eligibility: e, specialPopulation: [], strengthTrainingMonths: strengthBand.months,
                                    runTrainingMonths: runMonths, exerciseRotationPreference: "COACH_DECIDES",
                                    goals: IntakeGoals(run: RunGoal(kind: "RACE", event: GoalEvent(kind: race.rawValue, date: raceDay)), strength: strengthAim.rawValue),
                                    equipment: equipment, recent: recent, performanceAnchors: anchors)
        func engine(_ days: Set<Int>) -> [Int]? {
            let mapped = days.compactMap { Self.engineDay($0, start: startDate) }
            return mapped.count == days.count ? mapped.sorted() : nil
        }
        guard let engineStrength = engine(strengthDays), let engineRun = engine(runDays), let engineLong = Self.engineDay(longRunDay, start: startDate)
        else { return .incomplete }
        let schedule = TrainingSchedule(strengthDays: engineStrength, strengthMinutes: strengthMinutes, runDays: engineRun, runMinutes: runMinutes,
                                        longRunMinutes: longRunMinutes, longRunDay: engineLong, runTurn: Self.noShift, strengthTurn: Self.noShift)
        return .ready(OnboardingAnswers(athlete: athlete, schedule: schedule, weeks: weeks, startDate: startDate))
    }

    /// 29: "Treino" is necessary (the plan is built only with it); the other two are the athlete's toggles, off until turned on.
    var consents: Consents { Consents(coaching: true, healthSignals: consentHealthSignals, learning: consentLearning) }
}
