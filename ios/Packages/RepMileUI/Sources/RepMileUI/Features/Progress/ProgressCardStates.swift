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
    struct Capacity: Equatable { let kind: String; let estimate: DistanceEstimate? }
    /// "Séries por grupo" (`730:748`): the descriptive reading and its planned sets by primary muscle.
    struct Exposure: Equatable { let exposure: StrengthExposure; let planned: [String: Double] }

    static let emptyCapacity = "progress.empty.capacity"
    static let emptyEstimates = "progress.empty.estimates"
    static let emptyResults = "progress.empty.results"
    static let emptyLoads = "progress.empty.loads"
    static let emptyExposure = "progress.empty.exposure"
    static let emptySplit = "progress.empty.split"

    let capacity: Capacity?
    let estimates: CardState<[String: DistanceEstimate]>
    let results: CardState<[RunResult]>
    let loads: CardState<[LoadProgress]>
    let exposure: CardState<Exposure>
    let split: CardState<ProgressDigest.TimeSplit>

    init(digest: ProgressDigest, weeks: [Week], entries: [LoggedEntry], readings: Readings?) {
        let calibration = readings?.runCalibration
        capacity = ProgressDigest.goalEvent(weeks: weeks, forecast: readings?.runForecast)
            .map { Capacity(kind: $0, estimate: calibration?.estimates?[$0]) }
        if let e = calibration?.estimates, !e.isEmpty { estimates = .value(e) } else { estimates = .empty(Self.emptyEstimates) }
        if let r = calibration?.actualResults, !r.isEmpty { results = .value(r) } else { results = .empty(Self.emptyResults) }
        let l = LoadProgress.from(entries)
        loads = l.isEmpty ? .empty(Self.emptyLoads) : .value(l)
        // Fail closed: only a descriptive reading with planned sets draws bars (executed zero is a real zero against them).
        if let s = readings?.strengthExposure, s.isDescriptiveOnly, let planned = s.planned?.byPrimaryMuscle, !planned.isEmpty {
            exposure = .value(Exposure(exposure: s, planned: planned))
        } else {
            exposure = .empty(Self.emptyExposure)
        }
        split = digest.timeSplit.map(CardState.value) ?? .empty(Self.emptySplit)
    }
}

extension ProgressDigest {
    /// The plan's "x de y sessões feitas" (`728:104`, `728:125`): the sessions due so far once one is due; before that, the week's own
    /// planned sessions with nothing done (a real zero, "0 de 7"); with no planned session yet, the count has not started.
    enum PlanCount: Equatable {
        case due(done: Int, of: Int)
        case week(planned: Int)
        case notStarted
    }

    /// Sessions the current week plans (skipped ones left out, as `due`).
    static func planned(_ w: WeekCell) -> Int { w.summary.days.flatMap(\.rows).filter { $0.state != .skipped }.count }

    var planCount: PlanCount {
        if due > 0 { return .due(done: done, of: due) }
        if let c = current, Self.planned(c) > 0 { return .week(planned: Self.planned(c)) }
        return .notStarted
    }

    /// "Semana 1 de 12: 0 de 7 sessões feitas." for the current week: due so far, else the week's planned sessions, else nil (none planned).
    static func weekCount(_ w: WeekCell) -> (done: Int, of: Int)? {
        if let due = w.due, due > 0 { return (w.done, due) }
        let p = planned(w)
        return p > 0 ? (0, p) : nil
    }
}
