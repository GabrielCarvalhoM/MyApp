import CoachingPresentation
import Foundation

/// #158: the onboarding answers as the CCP-ONB-1 contract carries them (field by field in
/// `audits/v1-ios-integration-2026-11-26/results/i109-ccp-onb/CCP-ONB-1.md`). Only what a screen of the flow asked is sent; what it did not
/// ask is `nil` and omitted (no sporting default, nothing zero-filled). Screens held out of the flow send nothing: 07 Prioridade
/// (`temporaryPreference`), 15 Treinador (`coaching`), 26 Cargas conhecidas (`knownExercises`) and `838:4011` (the same-day order confirmation).
extension OnboardingDraft {
    /// SSCTR 27/11 (D12, D13): "Nunca corri" and "Já corri e parei" send 0 (never the past months); otherwise the band of 22. `nil` for
    /// "Só força" (the sport was not asked: never 0).
    var runTrainingMonths: Int? {
        guard runs else { return nil }
        guard runAim == .noRace(.startRunning) else { return runBand?.months }
        switch runStart {
        case .never, .stopped: return 0
        case .current: return runBand?.months
        case nil: return nil
        }
    }

    /// 25: "Nunca treinei" is zero days (the athlete's answer); `nil` for "Só corrida".
    var recentStrengthDaysPerWeek: Int? { lifts ? (strengthBand == .never ? 0 : recentStrengthDays) : nil }

    /// The last four weeks of running (CCP-ONB-1: each fact optional, never zero-filled). "Nunca corri" is zero (true facts); "Já corri e
    /// parei" sends the days of 21b only ("Nenhum" is zero days, minutes and longest run); everyone else the counters of 21.
    var recentRun: (days: Int?, minutes: Int?, longest: Int?) {
        guard runs else { return (nil, nil, nil) }
        if runAim == .noRace(.startRunning) {
            switch runStart {
            case .never: return (0, 0, 0)
            case .stopped:
                guard let r = recentRunDaysChoice else { return (nil, nil, nil) }
                return r == RecentRunDays.none ? (0, 0, 0) : (r.rawValue, nil, nil)
            case .current, nil: break
            }
        }
        return (recentRunDays, recentRunMinutes, longestRunMinutes)
    }

    var recent: RecentTraining {
        let r = recentRun
        return RecentTraining(strengthDaysPerWeek: recentStrengthDaysPerWeek, runDaysPerWeek: r.days, runMinutesPerWeek: r.minutes, longestRunMinutes: r.longest)
    }

    /// The recent result (23, 24). `[]` with "Não tenho resultado recente", "Nunca corri" (23 not asked) or "Só força"; `nil` while unanswered.
    /// 24 "Condições": "Normais" → `[]`; "Calor ou subida" has no single engine code (CCP-ONB-1 §D20) and is not encoded.
    var anchors: [PerformanceAnchor]? {
        guard runs else { return [] }
        guard hasResult == true else { return hasResult == false || runStart == .never ? [] : nil }
        guard let d = resultDistance, let total = resultTotalSeconds, let day = resultDay, let measure = resultMeasure,
              let effort = resultEffort, let tolerated = resultTolerated else { return nil }
        // Founder #120 item 10 B: a "Teste" whose method the contract cannot carry calibrates nothing. It is not sent (no MANUAL default,
        // SSCTR on CCP-ONB-1) and stays in the local profile; the onboarding is not held.
        guard let kind = measure.kind else { return [] }
        // #179 (CCP-ANCHOR-1, SSCTR I179 A): a running result the athlete finished (24 asks the time) and said was tolerated is a completed
        // run of that duration, so the engine's recent-race reading can use it. Not tolerated or unanswered: `completed` is omitted (nil, never
        // false) and the result stays calibration evidence only.
        let finished = tolerated && Self.completedKinds.contains(kind)
        return [PerformanceAnchor(kind: kind, distance: d.rawValue, seconds: Double(total), date: day, measurement: measure.measurement,
                                  rpe: Double(effort), tolerated: tolerated, conditions: resultConditions == .normal ? [] : nil,
                                  sport: "RUN", completed: finished ? true : nil, durationMinutes: finished ? Double(total) / 60 : nil)]
    }

    /// The result kinds that are a run completed by the athlete (a lab test is not), SSCTR I179 A.
    static let completedKinds: Set<String> = ["RACE_RESULT", "TIME_TRIAL", "FIELD_TEST"]

    /// 05: the time goal in minutes (min + s/60); `nil` for "Seguir sem meta". Context only: the engine never paces from it.
    var timeGoalMinutes: Double? {
        guard !goalSkipped, let m = goalMinutes, let s = goalSeconds else { return nil }
        return Double(m) + Double(s) / 60
    }

    /// 27: "Nenhum destes" states no special population (`[]`). An item marked leaves the box unanswered, and the combined gestação/parto item
    /// has no code (#110): neither is ever "none" (`specialPopulationNotStated`).
    var specialPopulationGap: SpecialPopulationGap? {
        if careNone { return nil }
        return care.contains(.pregnancyOrPostpartum) ? .pregnancyOrPostpartumUnspecified : .notAnswered
    }

    /// Every answer the flow asks for the sports trained (the view never lets 29 open without them).
    private var complete: Bool {
        let run = !runs || (runAim != nil && (runAim?.race == nil || raceDay != nil) && !runDays.isEmpty && runMinutes != nil && longRunMinutes != nil
                            && longRunDay != nil && runTrainingMonths != nil && anchors != nil && recentRun.days != nil)
        let lift = !lifts || (strengthAim != nil && !strengthDays.isEmpty && strengthMinutes != nil && equipmentCodes != nil && strengthBand != nil
                              && recentStrengthDaysPerWeek != nil)
        return run && lift
    }

    /// The shared request, or why it cannot be sent. `today` dates the eligibility answer; `startDate` is the plan's first day, the one the
    /// athlete chose on 11b (#178).
    /// #158 (CCP-ONB-1 §X.1): a clinical sign marked on 27 always reaches the engine, which screens it before any other field: nothing holds
    /// it, not even an answer of another step missing. Every optional field left unanswered is omitted. QRE #169 P3: four keys the contract
    /// REQUIRES have no "unanswered" form — `goals.run.kind`, `goals.strength` (a String each), `equipment` and `performanceAnchors` (arrays);
    /// on that clinical-only path, and only there, an unanswered one goes as NONE / `[]`. The engine screens the sign first and enrols nothing
    /// (replay `results/i158-onboarding-contract/engine-replay.txt`, "clinical, aims unanswered"); recorded in that folder's EVIDENCE.md.
    func build(athleteId: String, today: String, startDate: String) -> IntakeBuild {
        guard let train, let age, careNone || !care.isEmpty else { return .incomplete }
        var e = eligibility; e.assessedAt = today
        let clinical = e.statesAClinicalFlag
        if !clinical, !complete { return .incomplete }
        var run = RunGoal(kind: "NONE"), weeks: Int?
        if train.runs, let aim = runAim {
            switch aim {
            case .race(let d):
                if let raceDay { run = RunGoal(kind: "RACE", event: GoalEvent(kind: d.rawValue, date: raceDay, timeGoalMinutes: timeGoalMinutes)) }
                weeks = raceDay.flatMap { Self.planWeeks(start: startDate, race: $0) }
            case .noRace(let a): run = RunGoal(kind: a.engineWord)
            }
        }
        var athlete = AthleteIntake(id: athleteId, ageYears: age, eligibility: e, specialPopulation: [],
                                    strengthTrainingMonths: lifts ? strengthBand?.months : nil, runTrainingMonths: runTrainingMonths,
                                    exerciseRotationPreference: "COACH_DECIDES",
                                    goals: IntakeGoals(run: run, strength: lifts ? strengthAim?.rawValue ?? "NONE" : "NONE"),
                                    equipment: lifts ? equipmentCodes ?? [] : [], recent: recent, performanceAnchors: anchors ?? [])
        athlete.specialPopulationNotStated = specialPopulationGap
        // #187: the weekdays go as the engine counts them, from the start (`engineDay`). A day that cannot be mapped (no valid start) holds a
        // request without a clinical sign; with one, the sign still reaches the engine (§X.1) and the day is left out.
        func engine(_ days: Set<Int>) -> [Int] { days.compactMap { Self.engineDay($0, start: startDate) }.sorted() }
        let strengthDays = lifts ? engine(self.strengthDays) : [], runDays = runs ? engine(self.runDays) : []
        let long = runs ? longRunDay.flatMap { Self.engineDay($0, start: startDate) } : nil
        if !clinical, strengthDays.count != (lifts ? self.strengthDays.count : 0) || runDays.count != (runs ? self.runDays.count : 0) || (runs && long == nil) {
            return .incomplete
        }
        // #147 B (Founder, Day-Based Training) on CCP-ONB-1: the athlete is never asked a shift or an order, so `runTurn`, `strengthTurn`,
        // the same-day order confirmation and `temporaryPreference` are omitted (nil), never "AM"/"PM" or "" (QRE #188 P2-2 / P3-4).
        let schedule = TrainingSchedule(strengthDays: strengthDays, strengthMinutes: lifts ? strengthMinutes : nil,
                                        runDays: runDays, runMinutes: runs ? runMinutes : nil,
                                        longRunMinutes: runs ? longRunMinutes : nil, longRunDay: long, runTurn: nil, strengthTurn: nil)
        let answers = OnboardingAnswers(athlete: athlete, schedule: schedule, weeks: weeks, startDate: startDate)
        switch answers.hold {
        case nil: return .ready(answers)
        case .specialPopulationNotStated(.pregnancyOrPostpartumUnspecified): return .held([.pregnancyCode])
        case .specialPopulationNotStated(.notAnswered), .raceWithoutWeeks: return .incomplete
        }
    }
}
