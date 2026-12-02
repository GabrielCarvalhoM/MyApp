import CoachingPresentation
import Foundation

/// #208 (Founder, 02/12; replaces the #168 rule that hid a card until it had data): every Progresso card the app draws from the Figma
/// (`728:68` Geral, `729:478` Corrida, `730:748` Força) is always on screen. It carries the record's value, zero included, or a short empty
/// state that names the milestone after which the card has something to show. Pure: nothing here estimates, invents a number or promises a
/// date. Goal-dependent items the engine does not send (goal time, key session, priority, milestones, watch signals) stay absent until #173.
enum CardState<Value: Equatable>: Equatable {
    /// The record's value (a real zero is a value).
    case value(Value)
    /// No value yet: the copy key of the empty state.
    case empty(String)
}

extension CardState {
    func map<T: Equatable>(_ f: (Value) -> T) -> CardState<T> {
        switch self {
        case .value(let v): .value(f(v))
        case .empty(let k): .empty(k)
        }
    }
}

struct ProgressCardStates: Equatable {
    /// "Corrida · capacidade atual estimada · <distância>" (`728:331`): the plan's race distance and the engine's estimate for it; a nil
    /// estimate is the card's empty state. Nil: the plan holds no race, so the card has no distance to speak of (goal-dependent, #173).
    struct Capacity: Equatable { let kind: String; let estimate: DistanceEstimate?; var emptyKey: String = ProgressCardStates.emptyNeutral }
    /// "Séries por grupo" (`730:748`): the descriptive reading and its planned sets by primary muscle.
    struct Exposure: Equatable { let exposure: StrengthExposure; let planned: [String: Double] }

    static let emptyCapacity = "progress.empty.capacity"
    static let emptyEstimates = "progress.empty.estimates"
    static let emptyResults = "progress.empty.results"
    static let emptyLoads = "progress.empty.loads"
    static let emptyExposure = "progress.empty.exposure"
    static let emptySplit = "progress.empty.split"
    /// No milestone can be named (QRE #213 P2): no reading, the reading off (DISABLED, NOT_APPLICABLE) or training paused.
    static let emptyNeutral = "progress.empty.neutral"
    /// NOT_APPLICABLE with no run in the plan (the engine's RUNNING_NOT_PROGRAMMED): the run cards say so, never a milestone.
    static let emptyNoRun = "progress.empty.noRun"

    let capacity: Capacity?
    let estimates: CardState<[String: DistanceEstimate]>
    let results: CardState<[RunResult]>
    let loads: CardState<[LoadProgress]>
    let exposure: CardState<Exposure>
    let split: CardState<ProgressDigest.TimeSplit>

    /// `paused`: a hold, a block or a run-safety gate (`AppModel.unplannedRunGate`): every empty state is neutral, nothing promised.
    init(digest: ProgressDigest, weeks: [Week], entries: [LoggedEntry], readings: Readings?, paused: Bool) {
        let calibration = readings?.runCalibration
        // A milestone only while the engine computes the reading (QRE #213 P2): off or absent, the empty state names none.
        let status = calibration?.status.raw
        // "Not in your plan" only from weeks actually read, the engine's NOT_APPLICABLE and no hold (QRE #213 R2 P2): unread weeks are
        // no evidence of a plan without running.
        let noRun = !weeks.isEmpty && status == "NOT_APPLICABLE" && !paused && !weeks.contains { $0.sessions.contains { $0.sport.raw == "RUN" } }
        let runEmpty: (String) -> String = { milestone in
            if noRun { return Self.emptyNoRun }
            if paused || status == nil || status == "DISABLED" || status == "NOT_APPLICABLE" { return Self.emptyNeutral }
            return milestone
        }
        capacity = ProgressDigest.goalEvent(weeks: weeks, forecast: readings?.runForecast)
            .map { Capacity(kind: $0, estimate: calibration?.estimates?[$0], emptyKey: runEmpty(Self.emptyCapacity)) }
        if let e = calibration?.estimates, !e.isEmpty { estimates = .value(e) } else { estimates = .empty(runEmpty(Self.emptyEstimates)) }
        if let r = calibration?.actualResults, !r.isEmpty { results = .value(r) } else { results = .empty(runEmpty(Self.emptyResults)) }
        let l = LoadProgress.from(entries)
        loads = l.isEmpty ? .empty(paused ? Self.emptyNeutral : Self.emptyLoads) : .value(l)
        // Fail closed: only a descriptive reading with planned sets draws bars (executed zero is a real zero against them).
        if let s = readings?.strengthExposure, s.isDescriptiveOnly, let planned = s.planned?.byPrimaryMuscle, !planned.isEmpty {
            exposure = .value(Exposure(exposure: s, planned: planned))
        } else {
            exposure = .empty(paused ? Self.emptyNeutral : Self.emptyExposure)
        }
        split = digest.timeSplit.map(CardState.value) ?? .empty(paused ? Self.emptyNeutral : Self.emptySplit)
    }
}

/// The plan's count, one rule for Progresso (`728:104`, `728:125`) and Plano › Mês (`596:1781`): paused first, whatever is due (a hold, a
/// block or a run-safety gate: no number, QRE #213 P1 and R2 P1); then the sessions due so far once one is due; else the week's sessions
/// that can still be done (`countable`: executable and not projected) with nothing done ("0 de 7 previstas"); none: not started.
enum PlanCount: Equatable {
    case due(done: Int, of: Int)
    case week(planned: Int)
    case paused
    case notStarted

    static func countable(_ s: PlannedSession) -> Bool {
        s.status.raw != "REST" && s.status.raw != "SKIPPED" && s.executable && !s.projected
    }

    static func make(due: Int, done: Int, weekPlanned: Int, paused: Bool) -> PlanCount {
        if paused { return .paused }
        if due > 0 { return .due(done: done, of: due) }
        return weekPlanned > 0 ? .week(planned: weekPlanned) : .notStarted
    }
}

extension AppModel {
    /// Progresso and Plano › Mês pause their count and promise nothing (QRE #213 P1): a hold, a block or a run-safety gate, and no plan read
    /// (fail closed), exactly `unplannedRunGate`.
    var countPaused: Bool { unplannedRunGate != nil }
}

extension ProgressDigest {
    /// Sessions the current week plans that can still be done (`PlanCount.countable`; skipped rows left out, as `due`).
    static func planned(_ w: WeekCell) -> Int { w.summary.days.flatMap(\.rows).filter { $0.state != .skipped && PlanCount.countable($0.session) }.count }

    func planCount(paused: Bool) -> PlanCount {
        PlanCount.make(due: due, done: done, weekPlanned: current.map(Self.planned) ?? 0, paused: paused)
    }

    /// The current week's own count ("Semana 1 de 12: …"), by the same rule.
    static func weekCount(_ w: WeekCell, paused: Bool) -> PlanCount {
        PlanCount.make(due: w.due ?? 0, done: w.done, weekPlanned: planned(w), paused: paused)
    }
}
