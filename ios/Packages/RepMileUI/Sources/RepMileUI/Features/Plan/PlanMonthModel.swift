import CoachingPresentation
import Foundation

/// The month on screen in "Plano / Mês" (`596:1403`, `596:1812`): the plan-local month of `today` moved by `offset`, bounded by the plan's
/// own weeks; its calendar rows (Monday first, the days of the neighbouring months filling the first and last rows); the title and the
/// "Semanas X a Y · <fases>" line from the weeks it touches. Display only: dates and the phases the plan holds.
struct PlanMonthModel {
    let rows: [[String]]
    let title: String
    let subtitle: String?
    let canGoBack: Bool
    let canGoForward: Bool
    let todayMonthName: String
    private let month: Int, year: Int

    init(weeks: [Week], today: String, weekPlan: [WeekPlanEntry], offset: Int) {
        let cal = Fmt.calendar
        let anchor = Fmt.day(today) ?? weeks.first.flatMap { Fmt.day($0.startDate) } ?? Date(timeIntervalSince1970: 0)
        let first = cal.date(from: cal.dateComponents([.year, .month], from: anchor)) ?? anchor
        let shown = cal.date(byAdding: .month, value: offset, to: first) ?? first
        month = cal.component(.month, from: shown); year = cal.component(.year, from: shown)
        let shownDay = Fmt.dayString(shown)
        title = Fmt.monthName(shownDay).capitalized(with: Fmt.locale)
        todayMonthName = Fmt.monthName(Fmt.dayString(first))

        // The plan's span, by week starts: no navigation past the plan's first or last month.
        let starts = weeks.compactMap { Fmt.day($0.startDate) }
        let planFirst = starts.min().map { cal.date(from: cal.dateComponents([.year, .month], from: $0)) ?? $0 }
        let planLast = starts.max().flatMap { cal.date(byAdding: .day, value: 6, to: $0) }.map { cal.date(from: cal.dateComponents([.year, .month], from: $0)) ?? $0 }
        canGoBack = planFirst.map { shown > $0 } ?? false
        canGoForward = planLast.map { shown < $0 } ?? false

        // Calendar rows: from the Monday on or before the 1st to the Sunday on or after the last day.
        let days = cal.range(of: .day, in: .month, for: shown)?.count ?? 30
        let last = cal.date(byAdding: .day, value: days - 1, to: shown) ?? shown
        let lead = (cal.component(.weekday, from: shown) + 5) % 7      // Monday = 0
        let trail = (7 - (cal.component(.weekday, from: last) + 5) % 7 - 1)
        let begin = cal.date(byAdding: .day, value: -lead, to: shown) ?? shown
        let count = lead + days + trail
        let all = (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: begin) }.map(Fmt.dayString)
        rows = stride(from: 0, to: all.count, by: 7).map { Array(all[$0..<min($0 + 7, all.count)]) }

        // "Semanas 1 a 6 · Construção e Específico": the plan weeks that touch this month and their phases, in order.
        let monthDays = Set(all.filter { d in Fmt.day(d).map { cal.component(.month, from: $0) == cal.component(.month, from: shown) } ?? false })
        let touching = weeks.filter { w in
            guard let s = Fmt.day(w.startDate) else { return false }
            return (0..<7).contains { i in cal.date(byAdding: .day, value: i, to: s).map { monthDays.contains(Fmt.dayString($0)) } ?? false }
        }.map(\.index).sorted()
        if let lo = touching.first, let hi = touching.last {
            var phases: [String] = []
            for i in lo...hi { if let p = L.code("phase", weekPlan.first { $0.index == i }?.phase), !phases.contains(p) { phases.append(p) } }
            let range = lo == hi ? L.f("plan.month.week", "\(lo + 1)") : L.f("plan.month.weeks", "\(lo + 1)", "\(hi + 1)")
            subtitle = ([range] + (phases.isEmpty ? [] : [Self.joined(phases)])).joined(separator: " · ")
        } else {
            subtitle = nil
        }
    }

    private static func joined(_ items: [String]) -> String {
        let f = ListFormatter(); f.locale = Fmt.locale
        return f.string(from: items) ?? items.joined(separator: ", ")
    }

    func isInMonth(_ d: String) -> Bool {
        guard let date = Fmt.day(d) else { return false }
        return Fmt.calendar.component(.month, from: date) == month && Fmt.calendar.component(.year, from: date) == year
    }
}
