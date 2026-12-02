import CoachingPresentation
import SwiftUI

/// "Plano atual · desde …" (`728:104`): run, strength and plan, from the planned sessions the record keeps as done.
struct ProgressSummaryCards: View {
    let d: ProgressDigest
    /// A hold, a block or a run-safety gate: the count is paused, with no number (QRE #213 P1).
    let paused: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let s = d.start { Text(L.f("progress.summary.since", Fmt.dayMonthShort(s))).rmText(.micro, RM.Palette.textoTerciario) }
            HStack(alignment: .top, spacing: 12) {
                column(L.t("progress.tab.run"), Fmt.minutes(d.runMinutes), L.t("progress.unit.min"),
                       d.runsWithDistance > 0 ? L.f(d.runsWithDistance == 1 ? "progress.summary.km.one" : "progress.summary.km", Fmt.distance(km: d.runKm), "\(d.runsWithDistance)") : nil)
                column(L.t("progress.tab.strength"), Fmt.minutes(d.strengthMinutes), L.t("progress.unit.min"),
                       L.f("progress.summary.strength", "\(d.strengthSessions)", "\(d.strengthSets)"))
                plan
            }
        }
        .padding(.top, 20)
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-summary")
    }
    /// #208: due so far ("14 de 15"), else paused (no number), else the week's sessions with nothing done ("0 de 7 previstas"), else the
    /// count has not started (no number either).
    @ViewBuilder private var plan: some View {
        switch d.planCount(paused: paused) {
        case .due(let done, let due):
            column(L.t("progress.summary.plan"), "\(done)", L.f("progress.summary.of", "\(due)"),
                   L.t(done == due ? "progress.summary.plan.none" : "progress.summary.plan.some"))
        case .week(let planned):
            column(L.t("progress.summary.plan"), "0", L.f("progress.summary.of.planned", "\(planned)"), L.t("progress.summary.plan.week"))
        case .paused:
            column(L.t("progress.summary.plan"), nil, "", L.t("progress.summary.plan.paused"))
        case .notStarted:
            column(L.t("progress.summary.plan"), nil, "", L.t("progress.summary.plan.notStarted"))
        }
    }
    private func column(_ title: String, _ value: String?, _ unit: String, _ note: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).rmText(.detalhe, RM.Palette.textoSecundario)
            if let value {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).rmText(.numeroM).lineLimit(1).fixedSize()
                    Text(unit).rmText(.detalhe, RM.Palette.textoSecundario).lineLimit(1)
                }
            }
            if let note { Text(note).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// "Constância" (`728:125`): the week so far in one line, then every week of the plan in marks (run above, strength below; the height is the
/// duration), done solid, planned outlined, weeks ahead dashed, the race in milestone colour.
struct ProgressConstancy: View {
    let d: ProgressDigest
    let paused: Bool
    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let c = d.current {
                Text(L.f("progress.constancy.label", "\(c.index + 1)", "\(d.totalWeeks)")).rmText(.micro, RM.Palette.textoTerciario)
                (Text(L.f("progress.constancy.week", "\(c.index + 1)", "\(d.totalWeeks)") + " ").foregroundStyle(RM.Palette.textoSecundario)
                    + Text(line(c))
                        .foregroundStyle(RM.Palette.textoPrimario))
                    .font(RMTextStyle.manchete.font).fixedSize(horizontal: false, vertical: true)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(d.weeks, id: \.index) { w in cell(w) }
            }
            HStack(spacing: 14) {
                legend(L.t("progress.legend.done"), fill: true, dashed: false, color: RM.Palette.textoSecundario)
                legend(L.t("progress.legend.planned"), fill: false, dashed: false, color: RM.Palette.textoSecundario)
                legend(L.t("progress.legend.ahead"), fill: false, dashed: true, color: RM.Palette.textoSecundario)
                if d.weeks.contains(where: \.hasRace) { legend(L.t("progress.legend.race"), fill: false, dashed: false, color: RM.Palette.marco) }
            }
            Text(note).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 28)
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-consistency")
    }

    private var note: String {
        var s = d.today.map { L.f("progress.constancy.note", Fmt.weekdayAndDate($0).lowercased(with: Fmt.locale)) } ?? ""
        let ahead = d.ahead.map { $0.index + 1 }
        if let a = ahead.first, let b = ahead.last {
            s += " " + (a == b ? L.f("progress.constancy.provisional.one", "\(a)") : L.f("progress.constancy.provisional", "\(a)", "\(b)"))
        }
        return s
    }

    /// A past week's due count; the current one's as its line says (#208: "0 de 7" before anything is due).
    /// The current week's line by the shared rule (`PlanCount`): never a count of sessions a hold forbids.
    private func line(_ c: ProgressDigest.WeekCell) -> String {
        switch ProgressDigest.weekCount(c, paused: paused) {
        case .due(let done, let due): L.f("progress.constancy.count", "\(done)", "\(due)")
        case .week(let planned): L.f("progress.constancy.count.week", "0", "\(planned)")
        case .paused: L.t("progress.constancy.paused")
        case .notStarted: L.t("progress.constancy.none")
        }
    }

    private func count(_ w: ProgressDigest.WeekCell) -> (done: Int, of: Int)? {
        guard w.timing == .current else { return w.due.flatMap { $0 > 0 ? (w.done, $0) : nil } }
        switch ProgressDigest.weekCount(w, paused: paused) {
        case .due(let done, let due): return (done, due)
        case .week(let planned): return (0, planned)
        case .paused, .notStarted: return nil
        }
    }

    private func cell(_ w: ProgressDigest.WeekCell) -> some View {
        let current = w.timing == .current, n = count(w)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(L.f("progress.week.short", "\(w.index + 1)")).rmText(.tab, current ? RM.Palette.textoPrimario : RM.Palette.textoSecundario)
                Spacer(minLength: 2)
                if let n { Text(L.f("progress.constancy.cell", "\(n.done)", "\(n.of)")).rmText(.tab, RM.Palette.textoTerciario) }
                else if w.hasRace { Text(L.t("progress.constancy.race")).rmText(.tab, RM.Palette.marco) }
            }
            HStack(alignment: .center, spacing: 3) {
                ForEach(w.summary.days, id: \.date) { ConstancyMark(day: $0, ahead: w.timing == .ahead).frame(maxWidth: .infinity) }
            }
            .frame(height: 46)
        }
        .padding(6)
        .background(current ? RM.Palette.fundoElevado : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.f("plan.week.title", "\(w.index + 1)", "\(d.totalWeeks)") + (n.map { ", " + L.f("progress.constancy.cell", "\($0.done)", "\($0.of)") } ?? ""))
    }

    private func legend(_ t: String, fill: Bool, dashed: Bool, color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(fill ? color : .clear)
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(color, style: StrokeStyle(lineWidth: 1.2, dash: dashed ? [2, 2] : [])))
                .frame(width: 8, height: 8)
            Text(t).rmText(.detalhe, RM.Palette.textoSecundario).lineLimit(1)
        }
    }
}

/// One day of a constancy week: run above the line, strength below; up to 30 min, 31 to 60, more than 60.
struct ConstancyMark: View {
    let day: WeekSummary.Day
    let ahead: Bool
    var body: some View {
        let rows = day.rows.filter { $0.state != .skipped }
        VStack(spacing: 2) {
            marks(rows.filter { $0.session.sport.raw == "RUN" }, run: true).frame(maxHeight: .infinity, alignment: .bottom)
            Rectangle().fill(RM.Palette.linhaBase).frame(height: 1)
            marks(rows.filter { $0.session.sport.raw == "STRENGTH" }, run: false).frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityHidden(true)
    }
    @ViewBuilder private func marks(_ rows: [WeekSummary.Row], run: Bool) -> some View {
        if let r = rows.first {
            let done = r.state == .done
            let race = r.session.role.raw == "RACE"
            let color = race ? RM.Palette.marco : (run ? RM.Palette.corrida : RM.Palette.forca)
            let minutes = done ? r.entry?.minutes : r.session.prescription?.durationMinutes
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(done ? color : .clear)
                .overlay(RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .strokeBorder(done ? .clear : color, style: StrokeStyle(lineWidth: 1.2, dash: ahead ? [2, 2] : [])))
                .frame(width: 5, height: HistoryDayMark.height(minutes: minutes))
        }
    }
}
