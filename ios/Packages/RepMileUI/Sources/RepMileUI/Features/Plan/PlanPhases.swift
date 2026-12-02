import CoachingPresentation
import SwiftUI

/// "Fases até a prova · minutos por semana" (Figma 30 `509:351`, `596:2125`): run minutes above the line, strength sets below. Each week
/// shows the plan's planned volume as a muted bar and, over it, what the record keeps as done (solid): past weeks done, the current week
/// partly, weeks ahead only planned. A week the plan holds no figure for has no bar (never a placeholder height). Weeks are grouped under
/// their phase, every phase name whole (the row scrolls when it does not fit).
struct PhasesChart: View {
    let entries: [WeekPlanEntry]
    let current: Int
    let logged: LoggedEntries?
    let weeks: [Week]
    /// "Fases até a prova" on the Semana (`509:354`); "Volume até a prova" on the Fases tab (`596:2156`), which has no legend line.
    var title = L.t("plan.phases.title")
    var legend = true

    /// What the record keeps as done in the week starting `start`: run minutes and strength sets of planned sessions completed.
    static func done(start: String?, weeks: [Week], logged: LoggedEntries?) -> (runMinutes: Double, strengthSets: Double) {
        guard let start, let s = Fmt.day(start), let e = Fmt.calendar.date(byAdding: .day, value: 6, to: s) else { return (0, 0) }
        let end = Fmt.dayString(e)
        let rows = (logged?.entries ?? []).filter { !$0.superseded && !$0.unplanned && $0.completed && $0.date >= start && $0.date <= end }
        let run = rows.filter { $0.sport?.raw == "RUN" }.compactMap(\.minutes).reduce(0, +)
        let sets = rows.filter { $0.sport?.raw == "STRENGTH" }.compactMap(\.exercises).flatMap { $0 }.reduce(0) { $0 + $1.sets.count }
        return (run, Double(sets))
    }

    private var groups: [(name: String, entries: [WeekPlanEntry])] {
        entries.reduce(into: []) { acc, e in
            let n = L.code("phase", e.phase) ?? ""
            if let last = acc.last, last.name == n { acc[acc.count - 1].entries.append(e) } else { acc.append((n, [e])) }
        }
    }

    var body: some View {
        RMCard {
            HStack {
                Text(title).rmText(.subtitulo)
                Spacer()
                Text(L.t("plan.phases.unit")).rmText(.detalhe, RM.Palette.textoSecundario)
            }
            let maxRun = max(1, entries.compactMap(\.plannedRunMinutes).max() ?? 1)
            let maxSets = max(1, entries.compactMap(\.plannedStrengthSets).max() ?? 1)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(Array(groups.enumerated()), id: \.offset) { _, g in
                        VStack(alignment: .leading, spacing: 6) {
                            // The weeks spread over the group's width (a phase name wider than its weeks never leaves a slot without a date).
                            HStack(spacing: 0) {
                                ForEach(Array(g.entries.enumerated()), id: \.element.index) { i, e in
                                    if i > 0 { Spacer(minLength: 6) }
                                    column(e, maxRun: maxRun, maxSets: maxSets)
                                }
                            }
                            .frame(minWidth: CGFloat(g.entries.count) * 40 - 6, maxWidth: .infinity)
                            Capsule().fill(g.entries.contains { $0.index == current } ? RM.Palette.textoPrimario : RM.Palette.fundoTrilho).frame(height: 2)
                            Text(g.name).rmText(.tab, g.entries.contains { $0.index == current } ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                                .lineLimit(1).fixedSize()
                        }
                    }
                }
            }
            if legend { Text(L.t("plan.phases.legend")).rmText(.detalhe, RM.Palette.textoSecundario) }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("plan-phases")
    }

    private func column(_ e: WeekPlanEntry, maxRun: Double, maxSets: Double) -> some View {
        let done = e.index <= current ? Self.done(start: e.startDate, weeks: weeks, logged: logged) : (0, 0)
        return VStack(spacing: 4) {
            Text(e.plannedRunMinutes.map { Fmt.minutes($0) } ?? "").rmText(.tab, e.index == current ? RM.Palette.textoPrimario : RM.Palette.textoSecundario)
            Spacer(minLength: 0)
            if let planned = e.plannedRunMinutes {
                bar(planned: 90 * CGFloat(planned / maxRun), done: 90 * CGFloat(min(done.0, planned) / maxRun),
                    muted: RM.Palette.corridaPrevisto, solid: RM.Palette.corrida, alignment: .bottom)
            }
            Rectangle().fill(RM.Palette.linhaBase).frame(width: 34, height: 1)
            if let planned = e.plannedStrengthSets {
                bar(planned: 40 * CGFloat(planned / maxSets), done: 40 * CGFloat(min(done.1, planned) / maxSets),
                    muted: RM.Palette.forcaPrevisto, solid: RM.Palette.forca, alignment: .top)
            }
            Spacer(minLength: 0)
            Text(e.startDate.map(Fmt.dayMonthShort) ?? "").rmText(.tab, e.index == current ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                .fixedSize()
        }
        .frame(width: 34, height: 210)
        .background(e.index == current ? RM.Palette.fundoElevado2 : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([e.startDate.map(Fmt.shortDate), L.code("phase", e.phase), e.plannedRunMinutes.map { L.f("common.minutes", Fmt.minutes($0)) }]
            .compactMap { $0 }.joined(separator: ", "))
    }

    /// The planned volume muted, what was done solid over it from the line.
    private func bar(planned: CGFloat, done: CGFloat, muted: Color, solid: Color, alignment: Alignment) -> some View {
        ZStack(alignment: alignment) {
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(muted).frame(width: 26, height: max(2, planned))
            if done > 0 { RoundedRectangle(cornerRadius: 6, style: .continuous).fill(solid).frame(width: 26, height: done) }
        }
        .frame(height: max(2, planned), alignment: alignment)
    }
}
