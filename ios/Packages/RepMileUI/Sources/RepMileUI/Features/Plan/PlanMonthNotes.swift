import CoachingPresentation
import Foundation

/// The note under the calendar and the card under the legend of "Plano / Mês" (Figma 30 `596:1755`/`596:1779` for the month in course,
/// `596:1812` for the race month). Pure, from the plan's weeks, `weekPlan`, the record and the plan-local today; no sports rule:
/// - the race month says the race day (`596:1812` note) and, in "Rumo à prova", the days left and, only when the plan's own last three
///   weeks fall week on week, their run minutes (the start time, and "a força cai para manutenção", are not sent: absent);
/// - another month with weeks still ahead says which are provisional (`596:1756`);
/// - the month in course shows "No plano até hoje" (`596:1781`): the sessions due so far (before today, and today's already done), what
///   the record keeps as done, planned and done minutes per sport, and the next session. No time of day (#147).
struct PlanMonthNotes: Equatable {
    struct Card: Equatable {
        let label: String
        let title: String
        let body: String?
    }
    let note: String?
    let card: Card?

    /// `paused`: a hold, a block or a run-safety gate (the count has no number); `gated`: any host gate (`AppModel.globalGate`), no "Próxima"
    /// (QRE #213 P2: nothing reads as startable while the host stops every start).
    init(weeks: [Week], weekPlan: [WeekPlanEntry], logged: LoggedEntries?, today: String, currentIndex: Int?, isInMonth: (String) -> Bool,
         paused: Bool = false, gated: Bool = false) {
        let event = weeks.flatMap(\.sessions).compactMap { $0.prescription?.event }.first
        let eventName = event.flatMap { L.code("event", $0.kind) }
        let raceHere = event.map { isInMonth($0.date) } ?? false

        if raceHere, let event, let eventName {
            // "Depois da prova nada é marcado sozinho" only when the plan holds no session after the race (QRE #190 P2-2: the engine may
            // plan POST_EVENT / NEXT_BLOCK weeks after it).
            let after = weeks.flatMap(\.sessions).contains { $0.date > event.date && $0.status.raw != "REST" && $0.status.raw != "SKIPPED" }
            note = L.f(after ? "plan.month.raceNote.short" : "plan.month.raceNote", Fmt.weekdayLong(event.date) + " " + Fmt.dayNumber(event.date), eventName)
        } else if let currentIndex {
            let ahead = weeks.filter { w in w.index > currentIndex && Self.days(of: w.startDate).contains(where: isInMonth) }.map(\.index).sorted()
            if let lo = ahead.first, let hi = ahead.last {
                note = lo == hi ? L.f("plan.month.provisional.one", "\(lo + 1)") : L.f("plan.month.provisional.many", "\(lo + 1)", "\(hi + 1)")
            } else { note = nil }
        } else {
            note = nil
        }

        if raceHere, let event, let n = PlanPhasesModel.days(from: today, to: event.date), n >= 0 {
            let title = n == 0 ? L.t("plan.month.race.today") : n == 1 ? L.t("plan.month.race.dayLeft") : L.f("plan.month.race.daysLeft", "\(n)")
            // The three weeks that end with the race week, never the plan's last three (QRE #190 P2-2).
            let raceWeek = PlanPhasesModel.raceWeekIndex(event: event, entries: weekPlan)
            let last = weekPlan.filter { e in raceWeek.map { e.index <= $0 } ?? true }.sorted { $0.index < $1.index }.suffix(3).compactMap(\.plannedRunMinutes)
            let falling = last.count == 3 && last[0] > last[1] && last[1] > last[2]
            card = Card(label: L.t("plan.month.race.label"), title: title,
                        body: falling ? L.f("plan.month.race.taper", Fmt.minutes(last[0]), Fmt.minutes(last[1]), Fmt.minutes(last[2])) : nil)
        } else if isInMonth(today) {
            card = Self.toDate(weeks: weeks, logged: logged, today: today, paused: paused, gated: gated)
        } else {
            card = nil
        }
    }

    /// "18 de 18 sessões feitas" · "Corrida: 434 de 434 min previstos. Força: 358 de 358 min. Nenhuma sessão ficou por fazer. Próxima: …".
    /// #208 (Founder, 02/12; the card is always there): nothing due yet (the plan's first day) is a real zero against the week's planned
    /// sessions, "0 de 7 sessões feitas nesta semana"; with no session planned in today's week yet, the count has not started.
    static func toDate(weeks: [Week], logged: LoggedEntries?, today: String, paused: Bool = false, gated: Bool = false) -> Card {
        // Paused (QRE #213 R2 P1): no count, no minutes of sessions the hold withholds, no next session.
        if paused { return Card(label: L.t("plan.month.toDate.label"), title: L.t("plan.month.toDate.paused"), body: nil) }
        let entries = (logged?.entries ?? []).filter { !$0.superseded && !$0.unplanned }
        func entry(_ s: PlannedSession) -> LoggedEntry? { entries.first { $0.sessionId == s.id && $0.date == s.date } }
        let sessions = weeks.flatMap(\.sessions).filter { $0.status.raw != "REST" && $0.status.raw != "SKIPPED" }.sorted(by: TodayContent.dayOrder)
        let due = sessions.filter { $0.date < today || ($0.date == today && entry($0)?.completed == true) }
        let done = due.filter { entry($0)?.completed == true }
        func planned(_ sport: String) -> Double { due.filter { $0.sport.raw == sport }.compactMap { $0.prescription?.durationMinutes }.reduce(0, +) }
        func doneMinutes(_ sport: String) -> Double { done.filter { $0.sport.raw == sport }.compactMap { entry($0)?.minutes }.reduce(0, +) }
        var parts: [String] = []
        if planned("RUN") > 0 { parts.append(L.f("plan.month.toDate.run", Fmt.minutes(doneMinutes("RUN")), Fmt.minutes(planned("RUN")))) }
        if planned("STRENGTH") > 0 { parts.append(L.f("plan.month.toDate.strength", Fmt.minutes(doneMinutes("STRENGTH")), Fmt.minutes(planned("STRENGTH")))) }
        if !due.isEmpty, done.count == due.count { parts.append(L.t("plan.month.toDate.allDone")) }
        let next = sessions.first { $0.date >= today && $0.status.raw == "PLANNED" && $0.executable && !$0.projected && entry($0) == nil }
        if let next, !gated, !paused {
            let title = TodayContent.title(next).lowercased(with: Fmt.locale)
            parts.append(next.date == today ? L.f("plan.month.toDate.next.today", title)
                         : L.f("plan.month.toDate.next", title, Fmt.weekdayLong(next.date).lowercased(with: Fmt.locale)))
        }
        // The same rule as Progresso (`PlanCount`): today's plan week, its sessions that can still be done.
        let week = weeks.first { days(of: $0.startDate).contains(today) }.map { w in sessions.filter { days(of: w.startDate).contains($0.date) && PlanCount.countable($0) } } ?? []
        let label: String, title: String
        switch PlanCount.make(due: due.count, done: done.count, weekPlanned: week.count, paused: paused) {
        case .due(let d, let of): (label, title) = (L.t("plan.month.toDate.label"), L.f("plan.month.toDate.title", "\(d)", "\(of)"))
        case .week(let planned): (label, title) = (L.t("plan.month.toDate.label.week"), L.f("plan.month.toDate.title.week", "0", "\(planned)"))
        case .paused: (label, title) = (L.t("plan.month.toDate.label"), L.t("plan.month.toDate.paused"))
        case .notStarted: (label, title) = (L.t("plan.month.toDate.label"), L.t("plan.month.toDate.notStarted"))
        }
        return Card(label: label, title: title, body: parts.isEmpty ? nil : parts.joined(separator: " "))
    }

    static func days(of weekStart: String) -> [String] {
        guard let s = Fmt.day(weekStart) else { return [] }
        return (0..<7).compactMap { Fmt.calendar.date(byAdding: .day, value: $0, to: s) }.map(Fmt.dayString)
    }
}
