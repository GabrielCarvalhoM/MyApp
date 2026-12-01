import CoachingPresentation
import SwiftUI

/// The session's effort over time (Figma 31 `645:807`, `645:1407`): "forte" / "leve" on the left, one bar per step (height by the step's
/// RPE, width by its duration), the minute axis (0, two round marks, the total) and the parts under it: "Aquec.", the main part in the
/// run colour ("3 × 5 min" or "Contínuo · 35 min"), "Desaq.". Everything from `runSession(for:)`; decorative for VoiceOver (the steps list
/// below says the same).
struct StructureChart: View {
    let steps: [(step: RunStep, repeats: Int)]
    private let gutter: CGFloat = 40, barsHeight: CGFloat = 96

    private var expanded: [RunStep] { steps.flatMap { s in Array(repeating: s.step, count: max(1, s.repeats)) } }
    private var totalSeconds: Double { max(1, expanded.reduce(0) { $0 + ($1.target.seconds ?? 60) }) }
    private static func isEasy(_ s: RunStep) -> Bool { ["WARMUP", "COOLDOWN", "RECOVERY"].contains(s.kind.raw) }

    /// 0, the multiples of a round step (a third of the session, down to 5 min), and the total: "0 10 20 34 min", "0 15 30 45 min".
    static func ticks(totalMinutes: Double) -> [Double] {
        let step = max(5, (totalMinutes / 3 / 5).rounded(.down) * 5)
        var t: [Double] = [0]; var v = step
        while v < totalMinutes - step / 2 { t.append(v); v += step }
        return t + [totalMinutes.rounded()]
    }

    /// "3 × 5 min" when the main part repeats, else "Contínuo · 35 min" (nil when the session has no main part).
    var mainLabel: String? {
        let main = steps.filter { !["WARMUP", "COOLDOWN"].contains($0.step.kind.raw) }
        if let work = main.first(where: { $0.repeats > 1 && $0.step.kind.raw == "WORK" }), let s = work.step.target.seconds {
            return L.f("session.chart.reps", "\(work.repeats)", Fmt.number(s / 60, fraction: 1))
        }
        let seconds = main.reduce(0.0) { $0 + ($1.step.target.seconds ?? 0) * Double(max(1, $1.repeats)) }
        return seconds > 0 ? L.f("session.chart.steady", Fmt.minutes(seconds / 60)) : nil
    }

    var body: some View {
        let items = expanded, total = totalSeconds
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                let w = g.size.width - gutter
                ZStack(alignment: .topLeading) {
                    Text(L.t("session.chart.strong")).rmText(.tab, RM.Palette.textoSecundario).offset(y: 0)
                    Path { p in p.move(to: CGPoint(x: gutter, y: 6)); p.addLine(to: CGPoint(x: g.size.width, y: 6)) }
                        .stroke(RM.Palette.linhaBase, style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    Text(L.t("session.chart.easy")).rmText(.tab, RM.Palette.textoSecundario).offset(y: barsHeight - 34)
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(items.enumerated()), id: \.offset) { _, s in
                            let rpe = s.intensity?.rpe?.last ?? 3
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Self.isEasy(s) ? RM.Palette.corridaPrevisto : RM.Palette.corridaCheio)
                                .frame(width: max(4, (w - CGFloat(items.count) * 2) * CGFloat((s.target.seconds ?? 60) / total)),
                                       height: max(16, (barsHeight - 8) * CGFloat(rpe / 10)))
                        }
                    }
                    .frame(width: w, height: barsHeight, alignment: .bottomLeading)
                    .offset(x: gutter)
                }
            }
            .frame(height: barsHeight)
            Rectangle().fill(RM.Palette.linhaBase).frame(height: 1).padding(.leading, gutter)
            GeometryReader { g in
                let w = g.size.width - gutter, minutes = total / 60
                let ticks = Self.ticks(totalMinutes: minutes)
                ForEach(Array(ticks.dropLast().enumerated()), id: \.offset) { _, t in
                    Text(Fmt.minutes(t)).rmText(.tab, RM.Palette.textoTerciario).fixedSize()
                        .position(x: gutter + w * CGFloat(min(1, t / minutes)), y: 7)
                }
                // The total ("45 min") ends at the axis's end, inset from the edge at every text size.
                if let last = ticks.last {
                    Text(L.f("common.minutes", Fmt.minutes(last))).rmText(.tab, RM.Palette.textoTerciario).fixedSize()
                        .frame(width: g.size.width - 8, alignment: .trailing).position(x: (g.size.width - 8) / 2, y: 7)
                }
            }
            .frame(height: 14)
            HStack {
                if steps.contains(where: { $0.step.kind.raw == "WARMUP" }) { Text(L.t("session.chart.warmup")).rmText(.rotulo, RM.Palette.textoPrimario) }
                Spacer(minLength: 8)
                if let m = mainLabel { Text(m).rmText(.rotulo, RM.Palette.corrida) }
                Spacer(minLength: 8)
                if steps.contains(where: { $0.step.kind.raw == "COOLDOWN" }) { Text(L.t("session.chart.cooldown")).rmText(.rotulo, RM.Palette.textoPrimario) }
            }
            .padding(.leading, gutter)
            .padding(.top, 4)
        }
        .accessibilityHidden(true)
        .accessibilityIdentifier("session-chart")
    }
}
