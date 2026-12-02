import CoachingPresentation
import Foundation

/// "Plano / Fases" (Figma 30 `596:2125`): the plan to the race, phase by phase. Pure, from what the engine sends: the plan's weeks and its
/// `weekPlan` (phase and planned run minutes per week, GAP-07), the sessions' prescriptions, the record and the plan-local today. No sports
/// rule and no number of its own: what the engine does not send (the "1º limiar" progression count, the race's start time and window) is
/// absent, never filled in.
struct PlanPhasesModel: Equatable {
    enum WeekState: Equatable { case complete, past, current, provisional, unknown }
    enum Mark: Equatable { case none, planned, done }
    struct WeekRow: Equatable {
        let index: Int
        let label: String        // "S1"
        let range: String        // "26 out a 1 nov"
        let detail: String       // "200 min de corrida · 119 min de força"
        let state: WeekState
        let run: Mark, strength: Mark
    }
    struct Race: Equatable {
        let day: String          // "20"
        let title: String        // "Prova de 10 km"
        let detail: String       // "Domingo"
        let weekIndex: Int?
    }
    struct Section: Equatable {
        let eyebrow: String      // "Semanas 1 a 3 · 26 out a 15 nov"
        let name: String?        // "Construção"; nil when the engine sends no phase (no title is invented)
        let about: String?       // the Figma's line for that phase; nil for a phase the Figma does not describe
        let current: Bool
        let weeks: [WeekRow]
        let race: Race?
    }

    let raceEyebrow: String?     // "Prova de 10 km · dom 20 dez"
    let headlineLead: String     // "8 semanas, 4 fases."
    let headlineRest: String?    // "Você está na terceira semana."
    let intro: String            // "Começou em 26 de outubro. Hoje, quinta 12 nov: semana 3, Construção. Faltam 38 dias para a prova."
    let sections: [Section]
    /// The weeks of "Volume até a prova" (`596:2158`): up to the race week, as the title counts them (the plan ends at the race in the
    /// Figma); every week when the plan has no race.
    let chartEntries: [WeekPlanEntry]

    init(weeks: [Week], weekPlan: [WeekPlanEntry], logged: LoggedEntries?, today: String, currentIndex: Int?, totalWeeks: Int?) {
        let byIndex = Dictionary(weeks.map { ($0.index, $0) }, uniquingKeysWith: { a, _ in a })
        let entries = weekPlan.isEmpty ? weeks.compactMap { WeekPlanEntry.placeholder(index: $0.index, startDate: $0.startDate) } : weekPlan
        let event = weeks.flatMap(\.sessions).compactMap { $0.prescription?.event }.first
        let eventName = event.flatMap { L.code("event", $0.kind) }
        let start = entries.compactMap(\.startDate).min() ?? weeks.map(\.startDate).min()

        // "Prova de 10 km · dom 20 dez" (`596:2150`).
        raceEyebrow = event.flatMap { e in eventName.map { L.f("today.race.title", $0, Fmt.weekdayShort(e.date).lowercased(with: Fmt.locale) + " " + Fmt.dayMonthShort(e.date)) } }

        // "8 semanas, 4 fases." + "Você está na terceira semana." (`596:2151`). With a race, the weeks and phases up to the race week (QRE #190
        // P2-2: the weeks the engine plans after it, POST_EVENT / NEXT_BLOCK, are not "to the race").
        let raceWeek = Self.raceWeekIndex(event: event, entries: entries)
        let weeksToRace = raceWeek.map { rw in entries.filter { $0.index <= rw } } ?? entries
        let total = raceWeek.map { $0 + 1 } ?? totalWeeks ?? entries.count
        chartEntries = Self.toRace(weekPlan, weeks: weeks)
        // The phases the athlete sees named (a code without copy, e.g. POST_EVENT, gets no title, so it is not counted either).
        let phaseCodes = weeksToRace.compactMap { L.code("phase", $0.phase) }.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let weeksText = total == 1 ? L.t("plan.phases.count.week") : L.f("plan.phases.count.weeks", "\(total)")
        let phasesText = phaseCodes.count == 1 ? L.t("plan.phases.count.phase") : L.f("plan.phases.count.phases", "\(phaseCodes.count)")
        headlineLead = phaseCodes.isEmpty ? weeksText + "." : L.f("plan.phases.headline", weeksText, phasesText)
        let started = start.map { today >= $0 } ?? false
        if started, let i = currentIndex {
            let ordinal = L.t("plan.phases.ordinal.\(i + 1)")
            headlineRest = ordinal == "plan.phases.ordinal.\(i + 1)" ? L.f("plan.phases.now.number", "\(i + 1)") : L.f("plan.phases.now", ordinal)
        } else {
            headlineRest = nil
        }

        // "Começou em 26 de outubro. Hoje, quinta 12 nov: semana 3, Construção. Faltam 38 dias para a prova." (`596:2152`).
        var intro: [String] = []
        if let start { intro.append(L.f(started ? "plan.phases.started" : "plan.phases.starts", L.f("plan.phases.dayOfMonth", Fmt.dayNumber(start), Fmt.monthName(start)))) }
        if started, let i = currentIndex {
            let day = Fmt.weekdayLong(today).lowercased(with: Fmt.locale) + " " + Fmt.dayMonthShort(today)
            if let phase = L.code("phase", entries.first { $0.index == i }?.phase) { intro.append(L.f("plan.phases.today", day, "\(i + 1)", phase)) }
            else { intro.append(L.f("plan.phases.today.noPhase", day, "\(i + 1)")) }
        }
        if let event, let n = Self.days(from: today, to: event.date), n >= 1 {
            intro.append(n == 1 ? L.t("plan.phases.dayLeft") : L.f("plan.phases.daysLeft", "\(n)"))
        }
        self.intro = intro.joined(separator: " ")

        // The race row (`596:2330`): the day, "Prova de 10 km", the weekday. Start time and window are not sent: absent.
        let race = event.flatMap { e in eventName.map { name in
            Race(day: Fmt.dayNumber(e.date), title: L.f("plan.phases.raceName", name), detail: Fmt.weekdayLong(e.date), weekIndex: raceWeek)
        } }

        // Consecutive weeks of one phase are one section (`596:2207` …), in the plan's order.
        var groups: [[WeekPlanEntry]] = []
        for e in entries.sorted(by: { $0.index < $1.index }) {
            if let last = groups.last?.last, last.phase?.raw == e.phase?.raw { groups[groups.count - 1].append(e) } else { groups.append([e]) }
        }
        let raceGroup = race.flatMap { r in groups.firstIndex { g in g.contains { $0.index == r.weekIndex } } } ?? (race == nil ? nil : groups.count - 1)
        sections = groups.enumerated().map { gi, g in
            let rows = g.map { e in Self.row(e, week: byIndex[e.index], logged: logged, today: today, currentIndex: currentIndex, started: started) }
            let first = g.first!.index, last = g.last!.index
            let span = first == last ? L.f("plan.month.week", "\(first + 1)") : L.f("plan.month.weeks", "\(first + 1)", "\(last + 1)")
            let from = g.first!.startDate ?? byIndex[first]?.startDate, to = (g.last!.startDate ?? byIndex[last]?.startDate).flatMap { Self.end(of: $0) }
            let eyebrow = [span, from.flatMap { f in to.map { Self.range(f, $0) } }].compactMap { $0 }.joined(separator: " · ")
            return Section(eyebrow: eyebrow, name: L.code("phase", g.first!.phase), about: L.code("plan.phases.about", g.first!.phase),
                           current: started && g.contains { $0.index == currentIndex }, weeks: rows, race: gi == raceGroup ? race : nil)
        }
    }

    /// `started`: the plan's first day has come. Before it nothing is "Em curso" (QRE #190 P2-1): the plan view's week 0 reads as provisional.
    private static func row(_ e: WeekPlanEntry, week: Week?, logged: LoggedEntries?, today: String, currentIndex: Int?, started: Bool) -> WeekRow {
        let start = e.startDate ?? week?.startDate
        let s = week.map { WeekSummary(week: $0, logged: logged, weekPlan: e, today: today, currentIndex: currentIndex) }
        let state: WeekState
        switch s?.timing {
        case .past?: state = s.map { $0.totalSessions > 0 && $0.doneSessions == $0.totalSessions } == true ? .complete : .past
        case .current?: state = started ? .current : .provisional
        case .ahead?: state = .provisional
        default: state = .unknown
        }
        let run = e.plannedRunMinutes ?? s.map(\.runPlannedMinutes)
        let strength = s.map(\.strengthPlannedMinutes).flatMap { $0 > 0 ? $0 : nil }
        // "199 min · limiar controlado 3 × 5 min · força 120 min" for the week in course and ahead (`596:2252`, `596:2270`), from the first
        // run session with intervals; "200 min de corrida · 119 min de força" otherwise (`596:2224`).
        let key = (state == .current || state == .provisional) ? week.flatMap(Self.keySession) : nil
        let detail: String
        if let key {
            detail = [run.map { L.f("common.minutes", Fmt.minutes($0)) }, key, strength.map { L.f("plan.phases.detail.strengthShort", Fmt.minutes($0)) }]
                .compactMap { $0 }.joined(separator: " · ")
        } else {
            detail = [run.flatMap { $0 > 0 ? L.f("plan.phases.detail.run", Fmt.minutes($0)) : nil }, strength.map { L.f("plan.phases.detail.strength", Fmt.minutes($0)) }]
                .compactMap { $0 }.joined(separator: " · ")
        }
        func mark(_ planned: Int, _ done: Int) -> Mark { planned == 0 ? .none : done == planned ? .done : .planned }
        return WeekRow(index: e.index, label: L.f("plan.phases.weekLabel", "\(e.index + 1)"),
                       range: start.flatMap { st in end(of: st).map { range(st, $0) } } ?? "", detail: detail, state: state,
                       run: s.map { mark($0.runSessions, $0.runDone) } ?? (run.map { $0 > 0 ? .planned : .none } ?? .none),
                       strength: s.map { mark($0.strengthTotal, $0.strengthDone) } ?? .none)
    }

    /// "limiar controlado 3 × 5 min": the week's first run session with work intervals, as the engine prescribes it.
    static func keySession(_ w: Week) -> String? {
        let runs = w.sessions.filter { $0.sport.raw == "RUN" && $0.status.raw != "SKIPPED" && $0.status.raw != "REST" }.sorted(by: TodayContent.dayOrder)
        guard let s = runs.first(where: { $0.prescription?.work?.workMinutes != nil }), let work = s.prescription?.work, let minutes = work.workMinutes,
              let family = L.code("family", s.prescription?.family) else { return nil }
        return family.lowercased(with: Fmt.locale) + " " + L.f("session.chart.reps", "\(work.repetitions)", Fmt.minutes(minutes))
    }

    /// "26 out a 1 nov", "2 a 8 nov" (`596:2223`, `596:2237`).
    static func range(_ from: String, _ to: String) -> String {
        guard let a = Fmt.day(from), let b = Fmt.day(to) else { return "" }
        let sameMonth = Fmt.calendar.component(.month, from: a) == Fmt.calendar.component(.month, from: b)
        return L.f("plan.week.range", sameMonth ? Fmt.dayNumber(from) : Fmt.dayMonthShort(from), Fmt.dayMonthShort(to))
    }
    static func end(of weekStart: String) -> String? {
        Fmt.day(weekStart).flatMap { Fmt.calendar.date(byAdding: .day, value: 6, to: $0) }.map(Fmt.dayString)
    }
    /// The `weekPlan` weeks up to the race week (the plan ends at the race in the Figma, `596:2125`, `509:351`), in order; every week when
    /// the plan has no race. The charts "Volume até a prova" (Fases) and "Fases até a prova" (Semana) both read this.
    static func toRace(_ weekPlan: [WeekPlanEntry], weeks: [Week]) -> [WeekPlanEntry] {
        let event = weeks.flatMap(\.sessions).compactMap { $0.prescription?.event }.first
        let raceWeek = raceWeekIndex(event: event, entries: weekPlan)
        return weekPlan.filter { e in raceWeek.map { e.index <= $0 } ?? true }.sorted { $0.index < $1.index }
    }

    /// The plan week that holds the race day (`weekPlan`'s own start dates); nil without a race.
    static func raceWeekIndex(event: RaceEvent?, entries: [WeekPlanEntry]) -> Int? {
        guard let event else { return nil }
        return entries.first { w in w.startDate.map { contains(weekStart: $0, date: event.date) } ?? false }?.index
    }
    static func contains(weekStart: String, date: String) -> Bool { end(of: weekStart).map { date >= weekStart && date <= $0 } ?? false }
    static func days(from: String, to: String) -> Int? {
        guard let a = Fmt.day(from), let b = Fmt.day(to) else { return nil }
        return Fmt.calendar.dateComponents([.day], from: a, to: b).day
    }
}

extension WeekPlanEntry {
    /// A week the plan holds without a `weekPlan` row: its index and start, no phase, no planned figure (nothing is invented for it).
    static func placeholder(index: Int, startDate: String) -> WeekPlanEntry? {
        // WeekPlanEntry is Decodable-only; build it through its own decoding so no field gets a value the engine did not send.
        let json = "{\"index\":\(index),\"startDate\":\"\(startDate)\"}"
        return try? JSONDecoder().decode(WeekPlanEntry.self, from: Data(json.utf8))
    }
}
