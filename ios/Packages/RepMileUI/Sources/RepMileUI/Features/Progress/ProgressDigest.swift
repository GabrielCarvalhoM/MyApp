import CoachingPresentation
import Foundation

/// Progresso "Plano atual" (`728:68`) from the plan weeks, `weekPlan` and `loggedEntries` only, through `WeekSummary` (the same counts as
/// Plano). Planned sessions only: unplanned reports stay in Histórico. No metric the record does not keep; nothing estimated here.
struct ProgressDigest: Equatable {
    struct WeekCell: Equatable {
        let index: Int
        let summary: WeekSummary
        let hasRace: Bool
        var timing: WeekSummary.Timing { summary.timing }
        /// Planned sessions due by today and how many the record keeps as done (nil for a week ahead).
        let due: Int?, done: Int
    }

    let start: String?
    let today: String?
    let currentIndex: Int?
    let totalWeeks: Int
    let weeks: [WeekCell]

    init(weeks plan: [Week], logged: LoggedEntries?, weekPlan: WeekPlanProjection?, today: String?, currentIndex: Int?, totalWeeks: Int?) {
        start = plan.map(\.startDate).min()
        self.today = today
        self.currentIndex = currentIndex
        self.totalWeeks = totalWeeks ?? plan.count
        guard let today else { weeks = []; return }
        weeks = plan.sorted { $0.index < $1.index }.map { w in
            let s = WeekSummary(week: w, logged: logged, weekPlan: weekPlan?.weeks.first { $0.index == w.index }, today: today, currentIndex: currentIndex)
            let rows = s.days.flatMap(\.rows).filter { $0.state != .skipped }
            let due: [WeekSummary.Row]?
            switch s.timing {
            case .past: due = rows
            case .current: due = rows.filter { $0.state == .done || [.missed, .noRecord, .stopped, .elapsed].contains($0.state) }
            case .ahead, .unknown: due = nil
            }
            return WeekCell(index: w.index, summary: s, hasRace: w.sessions.contains { $0.role.raw == "RACE" },
                            due: due?.count, done: due?.filter { $0.state == .done }.count ?? 0)
        }
    }

    private var soFar: [WeekCell] { weeks.filter { $0.timing == .past || $0.timing == .current } }
    private var doneEntries: [(PlannedSession, LoggedEntry)] {
        soFar.flatMap { $0.summary.days.flatMap(\.rows) }.compactMap { r in r.state == .done ? r.entry.map { (r.session, $0) } : nil }
    }

    var due: Int { soFar.compactMap(\.due).reduce(0, +) }
    var done: Int { soFar.map(\.done).reduce(0, +) }

    var runMinutes: Double { doneEntries.filter { $0.0.sport.raw == "RUN" }.compactMap { $0.1.minutes }.reduce(0, +) }
    /// The distance each done run counts with: a contested distance counts as the smaller of the two (as the correction sheet says), else
    /// the measured one, else the declared one. Runs without a distance are not counted (`runsWithDistance`).
    static func countedKm(_ e: LoggedEntry) -> Double? {
        if let c = e.contested { return min(e.measuredKm ?? c.distanceKm, c.distanceKm) }
        return e.measuredKm ?? e.declaredKm
    }
    var runKm: Double { doneEntries.filter { $0.0.sport.raw == "RUN" }.compactMap { Self.countedKm($0.1) }.reduce(0, +) }
    var runsWithDistance: Int { doneEntries.filter { $0.0.sport.raw == "RUN" }.compactMap { Self.countedKm($0.1) }.count }
    var runSessions: Int { doneEntries.filter { $0.0.sport.raw == "RUN" }.count }
    var strengthMinutes: Double { doneEntries.filter { $0.0.sport.raw == "STRENGTH" }.compactMap { $0.1.minutes }.reduce(0, +) }
    var strengthSessions: Int { doneEntries.filter { $0.0.sport.raw == "STRENGTH" }.count }
    var strengthSets: Int { doneEntries.filter { $0.0.sport.raw == "STRENGTH" }.reduce(0) { $0 + ($1.1.exercises ?? []).reduce(0) { $0 + $1.sets.count } } }

    var current: WeekCell? { weeks.first { $0.timing == .current } }
    /// Weeks ahead of the current one: provisional until their turn.
    var ahead: [WeekCell] { weeks.filter { $0.timing == .ahead } }

    /// "Divisão do tempo": the closed weeks, their mean done minutes per week and the run/strength split of them.
    struct TimeSplit: Equatable { let weeks: [Int]; let perWeek: Double; let runPerWeek: Double; let strengthPerWeek: Double
        var runShare: Double { perWeek > 0 ? runPerWeek / perWeek : 0 }
    }
    var timeSplit: TimeSplit? {
        let past = weeks.filter { $0.timing == .past }
        guard !past.isEmpty else { return nil }
        let run = past.map(\.summary.runDoneMinutes).reduce(0, +) / Double(past.count)
        let str = past.map(\.summary.strengthDoneMinutes).reduce(0, +) / Double(past.count)
        guard run + str > 0 else { return nil }
        return TimeSplit(weeks: past.map { $0.index + 1 }, perWeek: run + str, runPerWeek: run, strengthPerWeek: str)
    }

    /// The race distance the plan holds (a RACE session), for the capacity card.
    static func goalEvent(weeks: [Week], forecast: RunForecast?) -> String? {
        forecast?.event?.kind.raw ?? weeks.flatMap(\.sessions).first { $0.role.raw == "RACE" }?.prescription?.event?.kind.raw
    }
}

extension Fmt {
    /// "200, 200 e 79" in the app's language.
    static func list(_ items: [String]) -> String { items.formatted(.list(type: .and).locale(locale)) }
}
