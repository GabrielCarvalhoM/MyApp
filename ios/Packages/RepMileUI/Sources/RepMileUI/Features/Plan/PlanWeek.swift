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

/// "Pista de raia dupla" (Figma `509:151`): the outer lane is a line (run), the inner one blocks (strength); each fills with what the
/// record keeps as done, from the top centre, clockwise. The inner lane has one block per strength session of the week (#176: three
/// sessions → three blocks), done ones solid, the others muted; a week without strength keeps the bare lane.
struct DoubleLaneRing: View {
    let runProgress: Double
    let done: Int, total: Int
    /// Strength sessions of the week (one block each) and how many the record keeps as done.
    var strengthSessions = 0, strengthDone = 0
    /// A week ahead (Figma `592:480`): nothing can be done yet, so the centre reads "7 sessões previstas".
    var ahead = false
    var body: some View {
        ZStack {
            // `509:151` on its 190 × 150 frame: outer lane centred on 7…183 × 20…130, inner on 27…163 × 40…110, both 14 pt.
            LaneShape(inset: CGSize(width: 7, height: 20)).stroke(RM.Palette.fundoTrilho, lineWidth: 14)
            LaneShape(inset: CGSize(width: 27, height: 40)).stroke(RM.Palette.fundoTrilho, lineWidth: 14)
            if runProgress > 0 {
                LaneShape(inset: CGSize(width: 7, height: 20)).trim(from: 0, to: min(1, runProgress))
                    .stroke(RM.Palette.corrida, style: StrokeStyle(lineWidth: 14, lineCap: .round))
            }
            ForEach(Self.blocks(count: strengthSessions), id: \.index) { b in
                LaneShape(inset: CGSize(width: 27, height: 40)).trim(from: b.from, to: b.to)
                    .stroke(b.index < strengthDone ? RM.Palette.forca : RM.Palette.forcaPrevisto, style: StrokeStyle(lineWidth: 14, lineCap: .butt))
            }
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
        .frame(width: 190, height: 150)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ahead ? "\(total) " + L.t("plan.ring.sessions") + " " + L.t("plan.ring.planned")
                            : "\(done) " + L.f("plan.ring.of", "\(total)") + " " + L.t("plan.ring.sessions"))
    }

    struct Block: Equatable { let index: Int; let from: CGFloat; let to: CGFloat }
    /// The inner lane's perimeter on the `509:151` frame (136 × 70 capsule) and the Figma's gap between blocks (≈ 10 pt, `Vector_6…8`).
    static let innerPerimeter: CGFloat = 2 * (136 - 70) + .pi * 70
    static let blockGap: CGFloat = 10
    /// One block per session, equal thirds for three, each centred on its share of the lane with half a gap on either side; the first
    /// starts just after the top centre (Figma: 95 → 99.9). No session, no block.
    static func blocks(count: Int) -> [Block] {
        guard count > 0 else { return [] }
        let half = count == 1 ? 0 : blockGap / innerPerimeter / 2
        return (0..<count).map { i in
            Block(index: i, from: CGFloat(i) / CGFloat(count) + half, to: CGFloat(i + 1) / CGFloat(count) - half)
        }
    }
}

/// A lane of the double-lane track: a capsule `inset` in from the frame, its path starting at the top centre and running clockwise, so a
/// trim from 0 fills as the Figma's lanes do.
struct LaneShape: Shape {
    let inset: CGSize
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset.width, dy: inset.height)
        let radius = min(r.width, r.height) / 2
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
        p.addArc(center: CGPoint(x: r.maxX - radius, y: r.midY), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + radius, y: r.midY), radius: radius, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}
