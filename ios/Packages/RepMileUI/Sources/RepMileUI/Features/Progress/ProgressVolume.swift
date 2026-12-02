import CoachingPresentation
import SwiftUI

/// "Minutos por semana · Planejado e feito" (`728:245`) and "Divisão do tempo" (`728:321`): run minutes above the line, strength minutes
/// below; past weeks show what was done, the current week done over planned, weeks ahead their provisional plan (dashed). The bars draw
/// progressively (motion priority 4). Strength is in minutes, as the frame: the planned minutes are the sessions' prescribed durations.
struct ProgressPlannedDone: View {
    let d: ProgressDigest
    /// #208: "Divisão do tempo" is always under the bars, with the closed weeks' split or its empty state.
    let split: CardState<ProgressDigest.TimeSplit>
    let drawn: Bool

    private let runH: CGFloat = 80, strH: CGFloat = 40

    var body: some View {
        let maxRun = max(1, d.weeks.map { max($0.summary.runPlannedMinutes, $0.summary.runDoneMinutes) }.max() ?? 1)
        let maxStr = max(1, d.weeks.map { max($0.summary.strengthPlannedMinutes, $0.summary.strengthDoneMinutes) }.max() ?? 1)
        RMCard {
            Text(L.t("progress.plannedDone.label")).rmText(.micro, RM.Palette.textoTerciario)
            Text(L.t("progress.plannedDone.title")).rmText(.titulo)
            HStack(alignment: .center, spacing: 6) {
                ForEach(d.weeks, id: \.index) { w in column(w, maxRun: maxRun, maxStr: maxStr) }
            }
            .padding(.top, 4)
            HStack(spacing: 14) {
                swatch(L.t("progress.tab.run"), RM.Palette.corrida, dashed: false, fill: true)
                swatch(L.t("progress.tab.strength"), RM.Palette.forca, dashed: false, fill: true)
                swatch(L.t("progress.legend.expected"), RM.Palette.textoSecundario, dashed: false, fill: false)
                swatch(L.t("progress.legend.provisional"), RM.Palette.textoSecundario, dashed: true, fill: false)
            }
            if let s = summaryText { Text(s).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
            RMDivider().padding(.vertical, 4)
            switch split {
            case .value(let t): splitView(t)
            case .empty(let key):
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("progress.split.title")).rmText(.subtitulo)
                    ProgressEmptyText(key: key)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("progress-split")
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("progress-volume")
    }

    private func label(_ w: ProgressDigest.WeekCell, run: Bool) -> String {
        let s = w.summary
        let (done, planned) = run ? (s.runDoneMinutes, s.runPlannedMinutes) : (s.strengthDoneMinutes, s.strengthPlannedMinutes)
        switch w.timing {
        case .past: return Fmt.minutes(done)
        case .current: return done == planned ? Fmt.minutes(done) : Fmt.minutes(done) + "/\n" + Fmt.minutes(planned)   // two lines: 12 columns are narrow
        case .ahead, .unknown: return planned > 0 ? Fmt.minutes(planned) : ""
        }
    }

    private func column(_ w: ProgressDigest.WeekCell, maxRun: Double, maxStr: Double) -> some View {
        let s = w.summary, ahead = w.timing == .ahead || w.timing == .unknown, current = w.timing == .current
        return VStack(spacing: 3) {
            Text(label(w, run: true)).rmText(.tab, RM.Palette.textoSecundario).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                .frame(height: 26, alignment: .bottom)
            bar(planned: s.runPlannedMinutes / maxRun, done: s.runDoneMinutes / maxRun, height: runH, color: RM.Palette.corrida, ahead: ahead, up: true)
            Rectangle().fill(RM.Palette.linhaBase).frame(height: 1)
            bar(planned: s.strengthPlannedMinutes / maxStr, done: s.strengthDoneMinutes / maxStr, height: strH, color: RM.Palette.forca, ahead: ahead, up: false)
            Text(label(w, run: false)).rmText(.tab, RM.Palette.textoSecundario).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                .frame(height: 26, alignment: .top)
            Text(L.f("progress.week.short", "\(w.index + 1)")).rmText(.tab, current ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(current ? RM.Palette.fundoElevado2 : .clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L.f("plan.week.title", "\(w.index + 1)", "\(d.totalWeeks)") + ", " + L.t("progress.tab.run") + " " + label(w, run: true).replacingOccurrences(of: "\n", with: "")
                            + ", " + L.t("progress.tab.strength") + " " + label(w, run: false).replacingOccurrences(of: "\n", with: ""))
    }

    private func bar(planned: Double, done: Double, height: CGFloat, color: Color, ahead: Bool, up: Bool) -> some View {
        ZStack(alignment: up ? .bottom : .top) {
            if planned > 0 {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(color.opacity(0.8), style: StrokeStyle(lineWidth: 1.5, dash: ahead ? [3, 3] : []))
                    .frame(width: 18, height: max(6, height * CGFloat(planned)))
            }
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(color)
                .frame(width: 18, height: drawn ? height * CGFloat(min(done, 1)) : 0)
        }
        .frame(height: height, alignment: up ? .bottom : .top)
    }

    private func swatch(_ t: String, _ c: Color, dashed: Bool, fill: Bool) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(fill ? c : .clear)
                .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(c, style: StrokeStyle(lineWidth: 1.2, dash: dashed ? [2, 2] : [])))
                .frame(width: 8, height: 8)
            Text(t).rmText(.detalhe, RM.Palette.textoSecundario).lineLimit(1)
        }
    }

    /// "Corrida: 200, 200 e 79 de 199 min. Força: 119, 119 e 120 de 120 min."
    private var summaryText: String? {
        let soFar = d.weeks.filter { $0.timing == .past || $0.timing == .current }
        guard !soFar.isEmpty else { return nil }
        func items(_ run: Bool) -> String {
            Fmt.list(soFar.map { w in
                let (done, planned) = run ? (w.summary.runDoneMinutes, w.summary.runPlannedMinutes) : (w.summary.strengthDoneMinutes, w.summary.strengthPlannedMinutes)
                return w.timing == .current ? L.f("progress.plannedDone.of", Fmt.minutes(done), Fmt.minutes(planned)) : Fmt.minutes(done)
            })
        }
        return L.f("progress.plannedDone.summary", items(true), items(false))
    }

    private func splitView(_ t: ProgressDigest.TimeSplit) -> some View {
        let run = Int((t.runShare * 100).rounded())
        return VStack(alignment: .leading, spacing: 8) {
            Text(L.t("progress.split.title")).rmText(.subtitulo)
            Text(L.f(t.weeks.count == 1 ? "progress.split.weeks.one" : "progress.split.weeks", Fmt.list(t.weeks.map(String.init)), Fmt.hoursMinutes(t.perWeek)))
                .rmText(.detalhe, RM.Palette.textoSecundario)
            GeometryReader { g in
                HStack(spacing: 4) {
                    Capsule().fill(RM.Palette.corrida).frame(width: max(0, (g.size.width - 4) * CGFloat(t.runShare)))
                    Capsule().fill(RM.Palette.forca)
                }
            }
            .frame(height: 8)
            HStack {
                Text(L.f("progress.split.run", "\(run)%", Fmt.hoursMinutes(t.runPerWeek))).rmText(.detalhe, RM.Palette.textoSecundario)
                Spacer()
                Text(L.f("progress.split.strength", "\(100 - run)%", Fmt.hoursMinutes(t.strengthPerWeek))).rmText(.detalhe, RM.Palette.textoSecundario)
            }
            Text(L.t("progress.split.note")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("progress-split")
    }
}
