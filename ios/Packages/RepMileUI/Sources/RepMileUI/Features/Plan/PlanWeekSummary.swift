import CoachingPresentation
import Foundation

/// Counts and day rows for one week of the Plano (Figma 30 `509:115`, `592:109`, `592:480`, `592:820`), from the plan and the record. No
/// sports rule: what the plan holds, what the record keeps, and where the week sits against the plan's own `weekIndex` and `today`.
struct WeekSummary: Equatable {
    /// Where the week sits against the plan view's current week (never the device's calendar). `unknown`: no plan index was read, so the
    /// week is neither past, current nor ahead (no "Próxima", no "Sem registro", no provisional notice, no closed-week footnote).
    enum Timing: Equatable { case past, current, ahead, unknown }
    /// A planned session's row. `missed` is the athlete's own "not done" (a record row with `completed == false`, never inferred);
    /// `noRecord` is a past day with no record row at all ("Sem registro"): a fact of the record, never read as "not done". `skipped`: the
    /// engine took the session out of the week (`status` SKIPPED, e.g. a day made unavailable): never "Próxima", never "Sem registro", and
    /// no planned volume counted for it. QRE #131 P2-3: only an executable PLANNED session can be "Próxima" or "Sem registro".
    /// `elapsed`: a past day with no record row that is not "sem registro" (the engine no longer offers it: not executable). Until FD-16
    /// it reads as past, never as still to come: muted, no dose, no turn (QRE #131 P3-1).
    /// `stopped`: the record keeps the session as not completed but with minutes the athlete did (`completed == false`, recorded minutes
    /// > 0: the engine reads it as partial). Until the FD-3 field (CCP-PLAN-1, #135) it is shown honestly: the recorded minutes, never
    /// "não feita", never complete or partial, and not counted as done. `missed` is only a not-done record with no minutes.
    enum RowState: Equatable { case planned, next, done, missed, noRecord, skipped, elapsed, stopped }
    struct Row: Equatable { let session: PlannedSession; let entry: LoggedEntry?; let state: RowState }
    struct Day: Equatable {
        let date: String
        let rows: [Row]
        /// Unplanned sessions the record keeps on this day ("avulsa, fora do plano").
        let unplanned: [LoggedEntry]
        var isRest: Bool { rows.isEmpty && unplanned.isEmpty }
    }

    let timing: Timing
    let days: [Day]
    let totalSessions: Int, doneSessions: Int
    let runPlannedMinutes: Double, runDoneMinutes: Double
    let runSessions: Int, runDone: Int
    let strengthTotal: Int, strengthDone: Int
    let strengthPlannedMinutes: Double, strengthDoneMinutes: Double
    let plannedMinutes: Double, doneMinutes: Double
    /// "hoje soma N min": the run minutes the plan holds for today (current week only; nil when none).
    let todayRunMinutes: Double?
    var runProgress: Double { runPlannedMinutes > 0 ? min(1, runDoneMinutes / runPlannedMinutes) : 0 }
    var strengthProgress: Double { strengthTotal > 0 ? Double(strengthDone) / Double(strengthTotal) : 0 }

    init(week: Week, logged: LoggedEntries?, weekPlan: WeekPlanEntry?, today: String, currentIndex: Int?) {
        let entries = (logged?.entries ?? []).filter { !$0.superseded }
        func entry(_ s: PlannedSession) -> LoggedEntry? { entries.first { !$0.unplanned && $0.sessionId == s.id && $0.date == s.date } }
        let timing: Timing = currentIndex.map { week.index < $0 ? .past : week.index == $0 ? .current : .ahead } ?? .unknown
        self.timing = timing
        let start = Fmt.day(week.startDate)
        let dates = (0..<7).compactMap { i in start.flatMap { Fmt.calendar.date(byAdding: .day, value: i, to: $0) }.map(Fmt.dayString) }
        let ordered = week.sessions.filter { $0.status.raw != "REST" }.sorted(by: TodayContent.dayOrder)
        func open(_ s: PlannedSession) -> Bool { s.status.raw == "PLANNED" && s.executable && !s.projected }
        // "Próxima": the first session of the current week still ahead of the athlete (today or later, no record row, executable PLANNED).
        // #147 B (QRE #188 P2-1): on a day with two or more such sessions none is "Próxima": the run drawn first is a representation, never
        // an order. Once one is done, the other is the one left (`509:115`).
        let ahead = timing == .current ? ordered.first { $0.date >= today && open($0) && entry($0) == nil } : nil
        let next = ahead.flatMap { a in ordered.filter { $0.date == a.date && open($0) && entry($0) == nil }.count > 1 ? nil : a }
        days = dates.map { d in
            let rows = ordered.filter { $0.date == d }.map { s -> Row in
                let e = entry(s)
                let state: RowState
                if let e { state = e.completed ? .done : ((e.minutes ?? 0) > 0 ? .stopped : .missed) }
                else if s.status.raw == "SKIPPED" { state = .skipped }
                else if s.id == next?.id && s.date == next?.date { state = .next }
                else if d < today && (timing == .current || timing == .past) { state = open(s) ? .noRecord : .elapsed }
                else { state = .planned }
                return Row(session: s, entry: e, state: state)
            }
            return Day(date: d, rows: rows, unplanned: entries.filter { $0.unplanned && $0.date == d }.sorted { ($0.observedAt ?? "") < ($1.observedAt ?? "") })
        }
        let all = days.flatMap(\.rows).filter { $0.state != .skipped }
        totalSessions = all.count
        doneSessions = all.filter { $0.state == .done }.count
        let runs = all.filter { $0.session.sport.raw == "RUN" }, strength = all.filter { $0.session.sport.raw == "STRENGTH" }
        func planned(_ rows: [Row]) -> Double { rows.compactMap { $0.session.prescription?.durationMinutes }.reduce(0, +) }
        func done(_ rows: [Row]) -> Double { rows.compactMap { $0.state == .done ? $0.entry?.minutes : nil }.reduce(0, +) }
        runPlannedMinutes = weekPlan?.plannedRunMinutes ?? planned(runs)
        runDoneMinutes = done(runs)
        runSessions = runs.count
        runDone = runs.filter { $0.state == .done }.count
        strengthTotal = strength.count
        strengthDone = strength.filter { $0.state == .done }.count
        strengthPlannedMinutes = planned(strength)
        strengthDoneMinutes = done(strength)
        plannedMinutes = planned(all)
        doneMinutes = done(all)
        let todayRun = runs.filter { $0.session.date == today }.compactMap { $0.session.prescription?.durationMinutes }.reduce(0, +)
        todayRunMinutes = timing == .current && todayRun > 0 ? todayRun : nil
    }
}

/// The detail line of a Plano row (Figma `509:115`, `592:109`, `592:820`): planned dose, or what the record keeps. Display only.
enum PlanRowDetail {
    static func planned(_ s: PlannedSession, presentation: PresentationSnapshot?) -> String {
        guard let p = s.prescription else { return "" }
        var parts: [String] = []
        if s.sport.raw == "STRENGTH" {
            if let m = p.durationMinutes { parts.append(L.f("common.minutes", Fmt.minutes(m))) }
            if let first = p.exercises?.first, let name = L.code("exercise", Code(raw: first.id)) {
                let dose = first.reps.map { L.f("session.setsReps", "\(first.sets)", "\($0)") }
                let load = first.load.flatMap { $0.mode.raw == "KNOWN" ? $0.value : nil }.map { L.f("plan.row.load", Fmt.number($0, fraction: 1)) }
                parts.append([name.lowercased(with: Fmt.locale), dose, load].compactMap { $0 }.joined(separator: " "))
            } else if let ex = p.exercises {
                parts.append(L.f("plan.row.exercises", "\(ex.count)"))
            }
        } else if let m = p.durationMinutes {
            let step = presentation?.runSession(for: s).flatMap(TodayContent.mainStep)
            parts.append(Fmt.rpe(step?.intensity?.rpe).map { L.f("today.card.run.detail", Fmt.minutes(m), $0) } ?? L.f("common.minutes", Fmt.minutes(m)))
        }
        return parts.joined(separator: " · ")
    }

    /// What the record keeps for a done session: run "40:22 · 6,3 km · esforço 3"; strength "41 min · 5 exercícios · 14 séries".
    static func done(_ s: PlannedSession, _ e: LoggedEntry) -> String {
        if s.sport.raw == "RUN" { return run(e) }
        // Only what the record keeps: a report without exercises shows no planned volume as if it were done (QRE #131 P2-4).
        let ex = e.exercises.flatMap { $0.isEmpty ? nil : ($0.count, $0.reduce(0) { $0 + $1.sets.count }) }
        return [e.minutes.map { L.f("common.minutes", Fmt.minutes($0)) }, ex.map { L.f("plan.row.exercisesSets", "\($0.0)", "\($0.1)") }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    static func unplanned(_ e: LoggedEntry) -> String {
        let head = e.sport?.raw == "RUN" ? [e.minutes.map { Fmt.clock($0 * 60) }, (e.measuredKm ?? e.declaredKm).map { Fmt.distance(km: $0) }]
            : [e.minutes.map { L.f("common.minutes", Fmt.minutes($0)) }]
        return (head.compactMap { $0 } + [L.t("plan.row.unplanned")]).joined(separator: " · ")
    }

    private static func run(_ e: LoggedEntry) -> String {
        [e.minutes.map { Fmt.clock($0 * 60) }, (e.measuredKm ?? e.declaredKm).map { Fmt.distance(km: $0) }, e.rpe.map { L.f("plan.row.rpe", Fmt.number($0)) }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}
