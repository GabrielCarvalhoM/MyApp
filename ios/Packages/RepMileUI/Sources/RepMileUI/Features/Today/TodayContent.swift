import CoachingPresentation
import Foundation

/// Everything Hoje shows, derived from the shared types only (plan view, logged entries, presentation, week plan, the host's startability).
/// A pure mapping: it decides no prescription, reason, load, zone or rule; it only selects and formats what the engine and the record hold.
struct TodayContent: Equatable {
    struct Mark: Equatable, Identifiable {
        /// `held`: neither done nor reported missed while nothing may start (a clinical hold or a persistent host gate): "em espera" (#99).
        enum Status: Equatable { case done, missed, planned, next, held }
        let id: String
        let sport: Sport
        let status: Status
        /// Logged minutes when done; prescribed minutes when planned (nil under a hold: nothing is invented).
        let minutes: Double?
        let title: String
        let details: [String]
        /// The card's state word: "Hoje" for every session of today not yet done, "Previsto", "Feito"… No ordinal, no "next" and no time of
        /// day: Day-Based Training (#147 B, SSCTR line 3; `572:203`, `508:69`): on a double day both cards read "Hoje" until one is done.
        let label: String
        let session: PlannedSession
    }
    struct Day: Equatable, Identifiable {
        var id: String { date }
        let date: String
        let isToday: Bool
        /// The day in the wide panel (#146): today by default; another day only while the athlete looks at it.
        var isFocused = false
        let marks: [Mark]
        var isRest: Bool { marks.isEmpty }
    }
    struct Race: Equatable {
        let title: String
        let daysLeft: String?
        let range: String?
        let low: String?
        let high: String?
        let estimateCaption: String?
        let base: String?
    }
    struct Phase: Equatable, Identifiable {
        let id: Int
        let name: String?
        let timing: Int  // -1 past, 0 current, 1 ahead
        /// The engine's `RACE_WEEK` phase: the track draws it as the flag (#122).
        var raceWeek = false
    }
    /// "Ver o treino de sábado" (`575:2269`) / "Ver o treino de amanhã" (`576:2363`): opens the focused day's first session; never a start.
    struct FocusAction: Equatable {
        let title: String
        let session: PlannedSession
        /// The white primary of the eve of week 1; the pill elsewhere.
        let primary: Bool
    }

    let header: String
    /// Nothing may start (a clinical hold or a persistent host gate): no next session, held marks, the neutral light (#99).
    let paused: Bool
    /// When the sign that raised the clinical hold was reported (`hold.since`, device time); nil without a hold or a parseable instant.
    let signalAt: String?
    let heroLead: String
    let heroRest: String
    let body: String?
    let weekLabel: String
    let days: [Day]
    let summary: String?
    let next: Mark?
    let startability: Startability?
    let race: Race?
    let phaseName: String?
    let phaseWeek: String?
    let phases: [Phase]
    /// The athlete looks at a day other than the default one (#146): "Voltar para hoje" shows and nothing may start from the hero.
    var awayFromToday = false
    var focusAction: FocusAction?
    /// Today has two or more sessions still to do and nothing holds them (#192 A, approved by the Founder, comment 7333135338): the athlete
    /// picks which one the start and "Ver o treino" take. A local interface state only: it changes nothing in the plan or the engine.
    var choosing = false
    /// The hint "Toque no outro treino para começar por ele" fits only when every session to choose from can start (QRE #188 P2-1); the view
    /// also hides it under a host gate.
    var pickHint = false

    /// `paused`: a clinical hold, or a persistent host gate that starts nothing (outside V1 scope, clinical human required). Then no session
    /// is "next", the hero never invites training and no start is offered, and no other day takes the focus (the hold's headline stays).
    /// `focus`: the day the athlete tapped (#146); ignored when it is not a day of this week. Looking at a day replans nothing.
    /// `selected`: on a double day, the session of today the athlete tapped (#147 B; #192 A, approved by the Founder, comment 7333135338):
    /// it takes the highlight, the start and "Ver o treino". Without one, the session drawn on top (run above the line) has them:
    /// a display position, never an order and never an engine criterion. Ignored unless it is a session of today still to do.
    static func build(plan: PlanView, logged: LoggedEntries?, presentation: PresentationSnapshot?, weekPlan: WeekPlanProjection?,
                      paused hostPaused: Bool = false, holdLayout: Bool = HoldPanel.layoutAvailable(), focus: String? = nil,
                      selected: String? = nil, startability: (PlannedSession) -> Startability) -> TodayContent {
        let today = plan.today
        let paused = hostPaused || plan.hold != nil || plan.state == .blocked
        let sessions = plan.week?.sessions ?? []
        let entries = (logged?.entries ?? []).filter { !$0.superseded }
        func doneEntry(_ s: PlannedSession) -> LoggedEntry? {
            entries.first { $0.sessionId == s.id && $0.date == s.date && $0.completed && $0.date <= today }
        }
        /// The athlete reported the session as not done (a record row with `completed == false`): never inferred from absence.
        func missedEntry(_ s: PlannedSession) -> LoggedEntry? {
            entries.first { $0.sessionId == s.id && $0.date == s.date && !$0.completed }
        }
        let todaySessions = sessions.filter { $0.date == today }.sorted(by: dayOrder)
        let toDo = paused ? [] : todaySessions.filter { doneEntry($0) == nil && missedEntry($0) == nil }
        let nextSession = toDo.first { $0.id == selected } ?? toDo.first

        func mark(_ s: PlannedSession) -> Mark? {
            guard let sport = Sport(code: s.sport.raw) else { return nil }
            let done = doneEntry(s)
            let status: Mark.Status = done != nil ? .done : missedEntry(s) != nil ? .missed : paused ? .held
                : (s.id == nextSession?.id && s.date == nextSession?.date ? .next : .planned)
            let minutes = done?.minutes ?? (paused ? nil : s.prescription?.durationMinutes)
            var details: [String] = []
            if let p = s.prescription, !paused {
                if sport == .strength, let ex = p.exercises {
                    details.append(L.f("today.card.strength.detail", "\(ex.count)", "\(ex.reduce(0) { $0 + $1.sets })"))
                    if let m = p.durationMinutes { details.append(L.f("common.minutes", Fmt.minutes(m))) }
                } else if sport == .run, let m = p.durationMinutes {
                    let step = presentation?.runSession(for: s).flatMap(Self.mainStep)
                    if let rpe = Fmt.rpe(step?.intensity?.rpe) { details.append(L.f("today.card.run.detail", Fmt.minutes(m), rpe)) } else { details.append(L.f("common.minutes", Fmt.minutes(m))) }
                    if let pace = step?.intensity?.pace { details.append(Fmt.paceBand(fast: pace.fastSecondsPerKm, slow: pace.slowSecondsPerKm)) }
                }
            }
            return Mark(id: s.id + s.date, sport: sport, status: status, minutes: minutes, title: Self.title(s), details: details,
                        label: s.date == today && status == .planned ? L.t("today.card.today") : WeekPanels.statusText(status), session: s)
        }

        // Seven plan-local days of the plan's current week.
        let start = plan.week.flatMap { Fmt.day($0.startDate) }
        let dates: [String] = (0..<7).compactMap { i in start.flatMap { Fmt.calendar.date(byAdding: .day, value: i, to: $0) }.map(Fmt.dayString) }
        let beforeStart = start.map { today < Fmt.dayString($0) } ?? false
        var days = dates.map { d -> Day in
            Day(date: d, isToday: d == today, marks: sessions.filter { $0.date == d }.sorted(by: dayOrder).compactMap(mark))
        }
        let todayMarks = days.first { $0.isToday }?.marks ?? []
        // The wide panel: today; on the eve of the plan, its first training day (`576:2363`); else none (seven equal panels).
        let firstTraining = beforeStart ? days.first { !$0.isRest }?.date : nil
        let defaultFocus = dates.contains(today) ? today : firstTraining
        let focusDate = !paused && focus.map(dates.contains) == true ? focus : defaultFocus
        days = days.map { var d = $0; d.isFocused = d.date == focusDate; return d }
        let away = focusDate != nil && focusDate != defaultFocus

        // Header.
        let weekNo = "\(plan.weekIndex + 1)", weeksTotal = "\(plan.weeks)"
        let header = away ? Fmt.longDay(focusDate ?? today)
            : beforeStart ? L.f("today.header.beforeStart", Fmt.longDay(today)) : L.f("today.header", Fmt.longDay(today), weekNo, weeksTotal)

        // Hero (the coach's voice: what passed in grey, what matters now in white). Descriptive only, from the plan's own codes.
        var lead: String, rest: String
        // `holdLayout`: the #99 copy is translated in this locale (else the #73 headline, translated, QRE P1).
        let clinicalHold = holdLayout && (plan.hold != nil || plan.state == .blocked)
        if clinicalHold {
            // #99 (Figma 72 `805:492` / `805:410`): the headline is the instruction at the engine's level, one tone.
            lead = ""; rest = L.t(plan.clinicalGuidance == .urgentCare ? "today.hero.urgent.interim" : "today.hero.held")
        } else if paused {
            lead = L.t("today.hero.paused"); rest = L.t("today.hero.paused.rest")
        } else if away, let focused = days.first(where: { $0.isFocused }) {
            (lead, rest) = Self.focusHero(focused, today: today)
        } else if todayMarks.count == 2, let done = todayMarks.first(where: { $0.status == .done }),
                  let left = todayMarks.first(where: { $0.status == .next || $0.status == .planned }),
                  L.translated(["today.hero.doneSport." + done.sport.rawValue, "today.hero.left." + (left.session.prescription?.family?.raw ?? left.sport.rawValue)]) {
            // (Untranslated in this language: the translated "two today" headline below, never a Portuguese line.)
            // `508:69`: "Força feita. Falta a corrida leve." (visual #188 P2-A): what was done, then what is left; never an order.
            lead = L.t("today.hero.doneSport." + done.sport.rawValue)
            rest = L.code("today.hero.left", left.session.prescription?.family) ?? L.t("today.hero.left." + left.sport.rawValue)
        } else if todayMarks.count >= 2 {
            lead = todayMarks.allSatisfy { $0.status == .done || $0.status == .missed } ? L.t("today.hero.done") : L.t("today.hero.two")
            rest = L.f("today.hero.pair", todayMarks[0].title, todayMarks[1].title.lowercased(with: Fmt.locale))
        } else if let m = todayMarks.first {
            lead = todayMarks.allSatisfy { $0.status == .done || $0.status == .missed } ? L.t("today.hero.done") : L.t("today.hero.one")
            rest = L.f("today.hero.single", m.title)
        } else if beforeStart, let s = plan.week?.startDate {
            (lead, rest) = Self.eveHero(start: s, first: days.first(where: { !$0.isRest }), today: today)
        } else {
            lead = L.t("today.hero.rest")
            let upcoming = days.first { $0.date > today && !$0.isRest }
            rest = upcoming.flatMap { d in d.marks.first.map { L.f("today.hero.rest.next", $0.title.lowercased(with: Fmt.locale) + ", " + Fmt.weekdayName(d.date)) } } ?? ""
        }
        let focusedMarks = days.first { $0.isFocused }?.marks ?? []
        // On a double day with one done, the body speaks of what is left only (`508:69`: no order).
        let partlyDone = todayMarks.count == 2 && todayMarks.contains { $0.status == .done } && todayMarks.contains { $0.status == .next || $0.status == .planned }
        let bodyMarks = away ? focusedMarks : partlyDone ? todayMarks.filter { $0.status == .next || $0.status == .planned } : todayMarks
        let body: String? = paused ? nil : bodyMarks.compactMap { m -> String? in
            guard let p = m.session.prescription else { return nil }
            if m.sport == .run, let mins = p.durationMinutes, let effort = L.code("effort", p.effortDomain) { return L.f("today.body.run", m.title, Fmt.minutes(mins), effort) }
            if m.sport == .strength, let ex = p.exercises { return L.f("today.body.strength", m.title, "\(ex.count)", "\(ex.reduce(0) { $0 + $1.sets })") }
            return nil
        }.joined(separator: " ").nilIfEmpty

        let focusedDay = days.first { $0.isFocused }
        // A change waiting (`575:1818`, `575:1827`): the panels show the plan in force; nothing changes without the athlete's ok.
        let inForce = plan.state == .pendingConfirmation && plan.pending != nil && !paused && !away
        let weekLabel = inForce && focusedDay?.isToday == true ? L.t("today.week.label.inForce")
            : Self.panelLabel(focusedDay, today: today, away: away, eve: !away && firstTraining != nil && focusDate == firstTraining)

        // Week summary from the record: sessions done of the week's sessions; the next rest day if any.
        let planned = sessions.filter { $0.status.raw != "REST" }
        let doneCount = planned.filter { doneEntry($0) != nil }.count
        let restDay = days.first { $0.isRest && $0.date >= today }
        let summary: String? = away ? L.t("today.focus.hint") : inForce ? L.t("today.week.summary.inForce") : planned.isEmpty || paused ? nil
            : (restDay.map { L.f("today.week.summary.rest", "\(doneCount)", "\(planned.count)", Fmt.onWeekday($0.date)) }
               ?? L.f("today.week.summary", "\(doneCount)", "\(planned.count)"))

        let next = away ? nil : todayMarks.first { $0.status == .next }
        var content = TodayContent(header: header, paused: paused, signalAt: holdLayout ? plan.hold?.since.flatMap { Fmt.instant($0) } : nil, heroLead: lead, heroRest: rest, body: body, weekLabel: weekLabel, days: days, summary: summary, next: next,
                            startability: next.map { startability($0.session) }, race: race(plan: plan, presentation: presentation, today: today),
                            phaseName: phaseName(plan: plan, weekPlan: weekPlan), phaseWeek: L.f("today.race.week", weekNo, weeksTotal),
                            phases: (weekPlan?.weeks ?? []).map { Phase(id: $0.index, name: L.code("phase", $0.phase), timing: $0.index < plan.weekIndex ? -1 : $0.index == plan.weekIndex ? 0 : 1,
                                                                           raceWeek: $0.phase?.raw == "RACE_WEEK") })
        content.awayFromToday = away
        content.choosing = !away && toDo.count >= 2
        content.pickHint = content.choosing && toDo.allSatisfy { startability($0) == .startable }
        content.focusAction = paused ? nil : Self.focusAction(focusedDay, today: today, away: away)
        return content
    }

    /// The order of a day's sessions: run above the line, strength below (#147: a representation, never a time of day), then the id.
    static func dayOrder(_ a: PlannedSession, _ b: PlannedSession) -> Bool {
        let ra = a.sport.raw == "RUN" ? 0 : 1, rb = b.sport.raw == "RUN" ? 0 : 1
        return (a.date, ra, a.id) < (b.date, rb, b.id)
    }

    static func title(_ s: PlannedSession) -> String {
        L.code("family", s.prescription?.family) ?? L.code("family", s.sport) ?? ""
    }
    /// The step that carries the session's effort (the first one that is not warm-up or cool-down).
    static func mainStep(_ p: RunSessionPresentation) -> RunStep? {
        p.blocks?.flatMap(\.steps).first { !["WARMUP", "COOLDOWN"].contains($0.kind.raw) }
    }
    static func phaseName(plan: PlanView, weekPlan: WeekPlanProjection?) -> String? {
        L.code("phase", weekPlan?.weeks.first { $0.index == plan.weekIndex }?.phase)
    }
    static func race(plan: PlanView, presentation: PresentationSnapshot?, today: String) -> Race? {
        let forecast = presentation?.readings?.runForecast
        guard let event = forecast?.event ?? plan.week?.sessions.compactMap({ $0.prescription?.event }).first,
              let eventName = L.code("event", event.kind) else { return nil }
        let estimate = presentation?.readings?.runCalibration?.estimates?[event.kind.raw]
        var range: String?, low: String?, high: String?
        if estimate?.status.raw == "AVAILABLE", let lo = estimate?.lowSeconds, let hi = estimate?.highSeconds {
            range = Fmt.clock(lo) + "–" + Fmt.clock(hi); low = Fmt.clock(lo); high = Fmt.clock(hi)
        }
        var base: String?
        if let ref = presentation?.readings?.runCalibration?.capacity?.reference, let km = ref.distanceKm, let s = ref.seconds, let d = ref.date {
            base = L.f("today.race.base", Fmt.distance(km: km), Fmt.clock(s), Fmt.shortDate(d))
        }
        var days: String?
        if let t = Fmt.day(today), let e = Fmt.day(event.date), let n = Fmt.calendar.dateComponents([.day], from: t, to: e).day, n >= 0 { days = L.f("today.race.days", "\(n)") }
        return Race(title: L.f("today.race.title", eventName, Fmt.weekdayAndDate(event.date)), daysLeft: days, range: range, low: low, high: high,
                    estimateCaption: range == nil ? nil : L.f("today.race.estimate", eventName), base: range == nil ? nil : base)
    }
}

extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

/// One banner of Today's banner area (#73).
enum TodayBanner: Equatable {
    case urgentHold
    case gate(NotStartableReason)
    case state(ClientState)
}

extension TodayContent {
    /// #175 A: before the plan's first day, NEEDS_INPUT left by a HOLD that asks nothing (the engine holding a report before week 1, #160:
    /// `missingInputs` empty) is no question for the athlete, so "Falta uma resposta sua" (`598:2601`) is never shown for it (QRE #187 P3-1).
    static func heldNothingToAnswer(_ plan: PlanView) -> Bool {
        PlanStart.notStarted(plan) != nil && plan.state == .needsInput && plan.lastDecision?.status.raw == "HOLD" && (plan.question?.missingInputs ?? []).isEmpty
    }

    /// Today's banners, in order: a hold at URGENT_CARE_ADVISED first and never hidden, not even by a host gate (QRE P3-2); then the host's
    /// gate; else the plan state's own banner (the urgent banner already stands for a blocked plan).
    static func banners(plan: PlanView, gate: NotStartableReason?) -> [TodayBanner] {
        let urgent = plan.clinicalGuidance == .urgentCare
        var out: [TodayBanner] = urgent ? [.urgentHold] : []
        if let gate, gate != .blocked {
            out.append(.gate(gate))
        } else if !urgent, [ClientState.blocked, .pendingConfirmation, .returning, .needsInput].contains(plan.state), !heldNothingToAnswer(plan) {
            out.append(.state(plan.state))
        }
        return out
    }
}
