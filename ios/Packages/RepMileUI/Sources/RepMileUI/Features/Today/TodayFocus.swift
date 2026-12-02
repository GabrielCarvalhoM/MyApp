import Foundation

/// Hoje's day focus (#146, Figma 20 `575:2151` "Outro dia em foco pelos painéis") and the eve of week 1 (`576:2363`). Pure: the headline,
/// the wide panel's label and the "Ver o treino de …" action of the focused day, from the marks `TodayContent` already built. Looking at
/// another day replans nothing and starts nothing; no time of day is named (Day-Based Training, #147).
extension TodayContent {
    /// "Sábado é dia de longão." (grey) + "80 min." (white): the `575:2178` headline without its time of day (#147), with the article-free
    /// "dia de" of #147's own example. A past day says "foi"; a rest day says it is rest. Two sessions are both named, run first.
    static func focusHero(_ day: Day, today: String) -> (lead: String, rest: String) {
        let weekday = Fmt.weekdayName(day.date).capitalizedFirst
        let past = day.date < today
        guard !day.isRest else { return (L.f(past ? "today.focus.rest.past" : "today.focus.rest", weekday), "") }
        let titles = day.marks.prefix(2).map { $0.title.lowercased(with: Fmt.locale) }
        let what = titles.count == 2 ? L.f("today.focus.pair", titles[0], titles[1]) : titles[0]
        let minutes = day.marks.prefix(2).compactMap { $0.minutes.map { L.f("common.minutes", Fmt.minutes($0)) } }
        let rest = minutes.count == 2 ? L.f("today.focus.pair", minutes[0], minutes[1]) : minutes.first ?? ""
        return (L.f(past ? "today.focus.day.past" : "today.focus.day", weekday, what), rest.isEmpty ? "" : rest + ".")
    }

    /// "Seu plano começa amanhã." (`576:2363`) / "Seu plano começa segunda-feira, 7 dez." (#175 A, `1693:504`): the plan's real first day,
    /// the one the athlete chose (#178), never assumed to be a Monday; then the first session. When the first day is a rest day, the first
    /// session names its own day. (The Figma's "Oito semanas até os 10 km." waits on #159: the plan's weeks are not the weeks to the race.)
    static func eveHero(start: String, first: Day?, today: String) -> (lead: String, rest: String) {
        let lead = PlanStart.sentence(start: start, today: today)
        guard let first, let mark = first.marks.first else { return (lead, "") }
        if first.date == start { return (lead, L.f("today.hero.single", mark.title)) }
        let when = isTomorrow(first.date, today: today) ? L.t("today.tomorrow").lowercased(with: Fmt.locale) : Fmt.weekdayName(first.date)
        return (lead, L.f("today.hero.beforeStart.first", mark.title.lowercased(with: Fmt.locale), when))
    }

    /// The wide panel's label: "Hoje" / "Hoje · dia duplo"; "Sábado · previsto" for another day (`575:2256`); "Amanhã · primeiro treino"
    /// on the eve of week 1 (`576:2363`).
    static func panelLabel(_ day: Day?, today: String, away: Bool, eve: Bool) -> String {
        guard let day else { return L.t("today.week.label") }
        let weekday = Fmt.weekdayName(day.date).capitalizedFirst
        if eve { return L.f("today.focus.first", isTomorrow(day.date, today: today) ? L.t("today.tomorrow") : weekday) }
        if away { return L.f("today.focus.label", weekday, day.marks.first?.label.lowercased(with: Fmt.locale) ?? L.t("today.focus.restLabel")) }
        return day.marks.count >= 2 ? L.t("today.week.label.double") : L.t("today.week.label")
    }

    /// "Ver o treino de sábado" while another day is focused; "Ver o treino de amanhã" (white primary) on the eve of week 1. Today keeps its
    /// own actions (start and "Ver o treino"); a rest day has none.
    static func focusAction(_ day: Day?, today: String, away: Bool) -> FocusAction? {
        guard let day, !day.isToday, let first = day.marks.first else { return nil }
        let title = isTomorrow(day.date, today: today) ? L.t("today.focus.view.tomorrow") : L.f("today.focus.view", Fmt.weekdayName(day.date))
        return FocusAction(title: title, session: first.session, primary: !away)
    }

    static func isTomorrow(_ date: String, today: String) -> Bool {
        guard let t = Fmt.day(today), let next = Fmt.calendar.date(byAdding: .day, value: 1, to: t) else { return false }
        return Fmt.dayString(next) == date
    }
}
