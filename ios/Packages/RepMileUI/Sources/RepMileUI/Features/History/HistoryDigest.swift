import CoachingPresentation
import Foundation

/// The chips of Histórico (`687:2326`). "Manual" is not offered: the record does not tell a hand-entered report from one recorded in the app
/// (both are the athlete's voice), so the chip would sort on a fact the app does not have.
enum HistoryFilter: String, CaseIterable, Identifiable {
    case all, run, strength, planned, unplanned, imported
    var id: String { rawValue }
    func matches(_ e: LoggedEntry) -> Bool {
        switch self {
        case .all: return true
        case .run: return e.sport?.raw == "RUN"
        case .strength: return e.sport?.raw == "STRENGTH"
        case .planned: return !e.unplanned && e.sessionId != nil
        case .unplanned: return e.unplanned || e.sessionId == nil
        case .imported: return HistoryDigest.isImported(e)
        }
    }
}

/// Histórico (`687:2298`) from `loggedEntries`, the plan weeks and `weekPlan` only: sections by plan week (and, outside the plan, by calendar
/// week), days newest first, each section's counts from `WeekSummary`. No metric beyond what the record keeps.
struct HistoryDigest: Equatable {
    enum Kind: Equatable { case current, past, outside(beforePlan: Bool) }
    struct Day: Equatable { let date: String; let entries: [LoggedEntry] }
    struct Section: Equatable, Identifiable {
        let id: String
        let kind: Kind
        let start: String
        let weekIndex: Int?
        let summary: WeekSummary?
        let phase: Code?
        let days: [Day]
    }

    let sections: [Section]
    /// The newest section before the plan's first week ("Antes do plano · …"); older ones show only their dates.
    var firstBeforePlanId: String? { sections.first { if case .outside(true) = $0.kind { return true }; return false }?.id }

    static func isImported(_ e: LoggedEntry) -> Bool { e.channels.map(\.raw) == ["DEVICE"] }

    init(entries all: [LoggedEntry], weeks: [Week], logged: LoggedEntries?, weekPlan: WeekPlanProjection?, today: String?, currentIndex: Int?,
         filter: HistoryFilter = .all, query: String = "", title: (LoggedEntry) -> String) {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let entries = all.filter { !$0.superseded && filter.matches($0) && (q.isEmpty || Self.matches($0, q, title: title)) }
            .sorted { ($0.date, $0.observedAt ?? "") > ($1.date, $1.observedAt ?? "") }
        let planStart = weeks.map(\.startDate).min()
        var out: [Section] = []
        for w in weeks.sorted(by: { $0.index > $1.index }) {
            guard let end = Self.addDays(w.startDate, 7) else { continue }
            let inWeek = entries.filter { $0.date >= w.startDate && $0.date < end }
            let isCurrent = w.index == currentIndex
            guard !inWeek.isEmpty || (isCurrent && filter == .all && q.isEmpty && !entries.isEmpty) else { continue }
            if let ci = currentIndex, w.index > ci, inWeek.isEmpty { continue }
            let wp = weekPlan?.weeks.first { $0.index == w.index }
            let summary = today.map { WeekSummary(week: w, logged: logged, weekPlan: wp, today: $0, currentIndex: currentIndex) }
            let kind: Kind = isCurrent ? .current : .past
            out.append(Section(id: "week-\(w.index)", kind: kind, start: w.startDate, weekIndex: w.index, summary: summary, phase: wp?.phase,
                               days: Self.days(inWeek)))
        }
        // Outside the plan's weeks: by calendar week (Monday first), newest first.
        let covered = Set(weeks.flatMap { w in (0..<7).compactMap { Self.addDays(w.startDate, $0) } })
        let outside = entries.filter { !covered.contains($0.date) }
        var byStart: [String: [LoggedEntry]] = [:]
        for e in outside { if let s = Self.mondayOf(e.date) { byStart[s, default: []].append(e) } }
        for s in byStart.keys.sorted(by: >) {
            out.append(Section(id: "outside-\(s)", kind: .outside(beforePlan: planStart.map { s < $0 } ?? false), start: s, weekIndex: nil,
                               summary: nil, phase: nil, days: Self.days(byStart[s] ?? [])))
        }
        sections = out.sorted { $0.start > $1.start }
    }

    private static func days(_ entries: [LoggedEntry]) -> [Day] {
        var order: [String] = []
        var by: [String: [LoggedEntry]] = [:]
        for e in entries { if by[e.date] == nil { order.append(e.date) }; by[e.date, default: []].append(e) }
        return order.map { Day(date: $0, entries: by[$0] ?? []) }
    }

    /// The title the row shows, or an exercise logged in the report (diacritics and case ignored).
    static func matches(_ e: LoggedEntry, _ q: String, title: (LoggedEntry) -> String) -> Bool {
        let names = [title(e)] + (e.exercises ?? []).map { L.code("exercise", Code(raw: $0.id)) ?? $0.id }
        return names.contains { $0.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    static func addDays(_ s: String, _ n: Int) -> String? {
        Fmt.day(s).flatMap { Fmt.calendar.date(byAdding: .day, value: n, to: $0) }.map(Fmt.dayString)
    }
    static func mondayOf(_ s: String) -> String? {
        guard let d = Fmt.day(s) else { return nil }
        let wd = Fmt.calendar.component(.weekday, from: d)   // 1 = Sunday
        return addDays(s, -((wd + 5) % 7))
    }
    /// "9–15 nov", "26 out–1 nov".
    static func range(_ start: String) -> String {
        guard let s = Fmt.day(start), let endS = addDays(start, 6), let e = Fmt.day(endS) else { return "" }
        let sameMonth = Fmt.calendar.component(.month, from: s) == Fmt.calendar.component(.month, from: e)
        return (sameMonth ? Fmt.dayNumber(start) : Fmt.dayMonthShort(start)) + "–" + Fmt.dayMonthShort(endS)
    }
}

extension HistoryDigest.Section {
    /// Planned sessions due by today (a session of today counts once the record keeps it as done) and how many of them are done.
    var dueAndDone: (due: Int, done: Int)? {
        guard let s = summary else { return nil }
        let rows = s.days.flatMap(\.rows).filter { $0.state != .skipped }
        switch kind {
        case .past: return (rows.count, rows.filter { $0.state == .done }.count)
        case .current:
            let due = rows.filter { $0.state == .done || [.missed, .noRecord, .stopped, .elapsed].contains($0.state) }
            return (due.count, due.filter { $0.state == .done }.count)
        case .outside: return nil
        }
    }
    /// Sessions still ahead in the current week.
    var ahead: Int { summary.map { $0.days.flatMap(\.rows).filter { [.planned, .next].contains($0.state) }.count } ?? 0 }
    var allImported: Bool { days.allSatisfy { $0.entries.allSatisfy(HistoryDigest.isImported) } }
}

/// "Desde o início do plano" (`687:2341`): the plan's start, the weeks so far, the two most logged load changes between comparable records,
/// and the past weeks whose planned sessions the record keeps all as done (a rest day is not a planned session, so "descanso conta").
struct HistorySinceStart: Equatable {
    let start: String
    let weeksSoFar: Int
    let loads: [LoadProgress]
    let completeWeeks: Int, pastWeeks: Int

    init?(weeks: [Week], logged: LoggedEntries?, weekPlan: WeekPlanProjection?, today: String?, currentIndex: Int?) {
        guard let start = weeks.map(\.startDate).min(), let currentIndex, let today else { return nil }
        self.start = start
        weeksSoFar = currentIndex + 1
        loads = Array(LoadProgress.from((logged?.entries ?? []).filter { $0.date >= start }).filter(\.compared).prefix(2))
        let past = weeks.filter { $0.index < currentIndex }.map { w in
            WeekSummary(week: w, logged: logged, weekPlan: weekPlan?.weeks.first { $0.index == w.index }, today: today, currentIndex: currentIndex)
        }
        pastWeeks = past.count
        completeWeeks = past.filter { $0.totalSessions > 0 && $0.doneSessions == $0.totalSessions }.count
        if loads.isEmpty && pastWeeks == 0 { return nil }
    }
}

/// The detail line of a Histórico row (`687:2403`, `687:2418`, `687:2442`): time (today only, as Plano), duration, and for strength the logged
/// sets and the first logged exercise with its load. Distances stay in `DistanceText` (measured, declared and contested apart). A partial log
/// shows the same facts with no status word (#186, `HistoryLogged`); only a record with nothing stated reads "Não feito".
enum HistoryRowDetail {
    static func line(_ e: LoggedEntry, now: Date = Date()) -> String {
        guard e.logged != .notDone else { return L.t("history.notDone") }
        let time = e.observedAt.flatMap { Fmt.timeToday($0, now: now) }
        if e.sport?.raw == "STRENGTH" {
            let ex = e.exercises ?? []
            let sets = HistoryLogged.statedSets(ex)
            return [time, minutes(e.minutes).map { L.f("common.minutes", Fmt.minutes($0)) }, sets > 0 ? L.f("history.row.sets", "\(sets)") : nil, mainLift(ex)]
                .compactMap { $0 }.joined(separator: " · ")
        }
        return [time, minutes(e.minutes).map { Fmt.clock($0 * 60) }].compactMap { $0 }.joined(separator: " · ")
    }

    /// "supino 4 × 5 a 72,5 kg": the first exercise with a logged load, its sets at the heaviest load's repetitions.
    static func mainLift(_ ex: [LoggedExercise]) -> String? {
        for x in ex {
            let loaded = x.sets.compactMap { s -> (Int, LoggedLoad)? in guard let r = s.reps, let l = s.load, l.unit.raw != "BODYWEIGHT" else { return nil }; return (r, l) }
            guard let top = loaded.max(by: { $0.1.value < $1.1.value }) else { continue }
            // Only the sets the record keeps at that very load (QRE #168 P2-1): 60, 65, 70, 72,5 × 5 is "1 × 5 a 72,5 kg", never "4 × 5".
            let n = loaded.filter { $0.0 == top.0 && $0.1.value == top.1.value && $0.1.unit == top.1.unit && $0.1.convention == top.1.convention }.count
            let name = (L.code("exercise", Code(raw: x.id)) ?? x.id).lowercased(with: Fmt.locale)
            let unit = top.1.unit.raw.lowercased() + (L.code("convention", top.1.convention).map { " " + $0 } ?? "")
            return L.f("history.row.lift", name, L.f("session.setsReps", "\(n)", "\(top.0)"), Fmt.number(top.1.value, fraction: 1), unit)
        }
        return nil
    }
}
