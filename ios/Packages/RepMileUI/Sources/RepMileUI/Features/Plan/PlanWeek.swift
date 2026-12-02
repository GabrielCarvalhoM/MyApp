import CoachingPresentation
import SwiftUI

// Plano · semana: the double-lane ring and the day rows of the week segment of `PlanScreen` (counts in `PlanWeekSummary.swift`).

extension Fmt {
    /// 154 → "2h34"; 45 → "45 min".
    static func hoursMinutes(_ minutes: Double) -> String {
        let m = Int(minutes.rounded())
        return m >= 60 ? String(format: "%dh%02d", m / 60, m % 60) : L.f("common.minutes", "\(m)")
    }
}

/// "Pista de raia dupla": the outer lane is a line (run), the inner one blocks (strength); each fills with what the record keeps as done.
struct DoubleLaneRing: View {
    let runProgress: Double, strengthProgress: Double
    let done: Int, total: Int
    /// A week ahead (Figma `592:480`): nothing can be done yet, so the centre reads "7 sessões previstas".
    var ahead = false
    var body: some View {
        ZStack {
            Capsule().stroke(RM.Palette.fundoTrilho, lineWidth: 16)
            Capsule().trim(from: 0, to: runProgress).stroke(RM.Palette.corrida, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .padding(-1)
            Capsule().inset(by: 20).stroke(RM.Palette.forcaPrevisto, style: StrokeStyle(lineWidth: 14, dash: [26, 4]))
            Capsule().inset(by: 20).trim(from: 0, to: strengthProgress).stroke(RM.Palette.forca, style: StrokeStyle(lineWidth: 14, dash: [26, 4]))
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(ahead ? total : done)").rmText(.numeroL)
                    Text(ahead ? L.t("plan.ring.sessions") : L.f("plan.ring.of", "\(total)")).rmText(.detalhe, RM.Palette.textoSecundario)
                }
                Text(L.t(ahead ? "plan.ring.planned" : "plan.ring.sessions")).rmText(.detalhe, RM.Palette.textoSecundario)
            }
            // Inside the inner lane at every text size (the ring is a fixed graphic): the reading scales down instead of covering it.
            .lineLimit(1).minimumScaleFactor(0.3)
            .frame(width: 100, height: 58)
        }
        .padding(8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ahead ? "\(total) " + L.t("plan.ring.sessions") + " " + L.t("plan.ring.planned")
                            : "\(done) " + L.f("plan.ring.of", "\(total)") + " " + L.t("plan.ring.sessions"))
    }
}

