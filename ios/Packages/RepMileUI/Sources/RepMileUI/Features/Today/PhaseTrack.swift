import SwiftUI

/// "Fases até a prova · o branco é a semana de agora" (Figma 20 `519:1101`; race week `576:1455`; large text 83 `889:605`).
/// One mark per week of `weekPlan`. The race week (the plan's last week, `RACE_WEEK`) is the flag, as in the Figma (7 dots + the flag for
/// "semana 3 de 8"); a plan without one keeps every week as a dot and the flag after them. A phase's dots are joined; phases are apart.
/// Each phase name is centred under its dots, clamped to the track; a name that would touch the one before it moves to the next free row
/// (#122), so no plan length or text size makes two names overlap.
struct PhaseTrack: View {
    let phases: [TodayContent.Phase]
    var body: some View {
        let geo = PhaseTrackGeometry(phases: phases)
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { g in
                let w = g.size.width
                ZStack(alignment: .topLeading) {
                    ForEach(geo.links, id: \.self) { i in
                        Path { p in p.move(to: CGPoint(x: geo.center(i - 1, width: w), y: 8)); p.addLine(to: CGPoint(x: geo.center(i, width: w), y: 8)) }
                            .stroke(geo.dots[i].timing <= 0 ? RM.Palette.textoSecundario : RM.Palette.fundoTrilho, lineWidth: 2)
                    }
                    ForEach(Array(geo.dots.enumerated()), id: \.offset) { i, p in
                        Circle().fill(p.timing < 0 ? RM.Palette.textoSecundario : p.timing == 0 ? RM.Palette.agora : RM.Palette.fundoApp)
                            .overlay(Circle().strokeBorder(p.timing > 0 ? RM.Palette.fundoTrilho : .clear, lineWidth: 1.5))
                            .frame(width: p.timing == 0 ? 12 : p.timing < 0 ? 8 : 7, height: p.timing == 0 ? 12 : p.timing < 0 ? 8 : 7)
                            .position(x: geo.center(i, width: w), y: 8)
                    }
                    if geo.raceWeekNow { Circle().fill(RM.Palette.marcoSuave).frame(width: 22, height: 22).position(x: geo.flagCenter(width: w), y: 8) }
                    RMIconView(.prova, size: 16).foregroundStyle(RM.Palette.marco).position(x: geo.flagCenter(width: w), y: 8)
                }
            }
            .frame(height: 16)
            PhaseLabelsLayout(geometry: geo) {
                ForEach(Array(geo.labelled.enumerated()), id: \.offset) { _, grp in
                    Text(grp.name ?? "").rmText(.tab, grp.current ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The track's marks and phase groups, and where the phase names go. Pure, so the layout is asserted without rendering (#122).
struct PhaseTrackGeometry: Equatable {
    struct Group: Equatable {
        let name: String?
        let first: Int, last: Int  // dot indices
        let current: Bool
    }
    /// The weeks drawn as dots (every week but a race week, which is the flag).
    let dots: [TodayContent.Phase]
    let groups: [Group]
    /// The race week is this week: the flag is lit ("Hoje é a prova", `576:1468`).
    let raceWeekNow: Bool

    /// The dots' and the flag's centres sit `inset` in from each end (Figma: 6 and 307 on a 313-pt track).
    static let inset: CGFloat = 6
    /// The least space between two names on one row.
    static let gap: CGFloat = 8
    static let rowSpacing: CGFloat = 2

    init(phases: [TodayContent.Phase]) {
        let raceWeek = phases.last.map { $0.raceWeek } ?? false
        dots = raceWeek ? Array(phases.dropLast()) : phases
        raceWeekNow = raceWeek && phases.last?.timing == 0
        var groups: [Group] = []
        for (i, p) in dots.enumerated() {
            if let g = groups.last, g.name == p.name {
                groups[groups.count - 1] = Group(name: g.name, first: g.first, last: i, current: g.current || p.timing == 0)
            } else {
                groups.append(Group(name: p.name, first: i, last: i, current: p.timing == 0))
            }
        }
        self.groups = groups
    }

    /// The groups that carry a name (an engine phase without copy shows none), each name once (#163 P18): a phase the plan returns to
    /// (e.g. "Construção" before and after a consolidation week) is named under its current run of weeks, else under its first.
    var labelled: [Group] {
        groups.enumerated().filter { i, g in
            guard let name = g.name else { return false }
            let same = groups.enumerated().filter { $0.element.name == name }
            return (same.first { $0.element.current } ?? same.first)?.offset == i
        }.map(\.element)
    }
    /// The dots joined to the one before them: same phase.
    var links: [Int] { groups.flatMap { g in g.first < g.last ? Array((g.first + 1)...g.last) : [] } }
    /// Marks on the track: the dots and the flag.
    var slots: Int { dots.count + 1 }

    func center(_ slot: Int, width: CGFloat) -> CGFloat {
        guard slots > 1 else { return width - Self.inset }
        return Self.inset + CGFloat(slot) * (width - 2 * Self.inset) / CGFloat(slots - 1)
    }
    func flagCenter(width: CGFloat) -> CGFloat { center(slots - 1, width: width) }
    func labelCenter(_ g: Group, width: CGFloat) -> CGFloat { (center(g.first, width: width) + center(g.last, width: width)) / 2 }

    /// The frame of each name (sizes in `labelled` order) on a track `width` wide: centred under its phase, kept inside the track, on the
    /// first row where it clears every name already there by `gap`. Rows stack downwards.
    func labelFrames(sizes: [CGSize], width: CGFloat) -> [CGRect] {
        let centers = labelled.map { labelCenter($0, width: width) }
        var rowEnds: [CGFloat] = []
        var placed: [(x: CGFloat, row: Int, size: CGSize)] = []
        for (c, s) in zip(centers, sizes) {
            let w = min(s.width, width)
            let x = min(max(c - w / 2, 0), width - w)
            let row = rowEnds.firstIndex { x >= $0 + Self.gap } ?? rowEnds.count
            if row == rowEnds.count { rowEnds.append(x + w) } else { rowEnds[row] = x + w }
            placed.append((x, row, CGSize(width: w, height: s.height)))
        }
        var rowHeights = [CGFloat](repeating: 0, count: rowEnds.count)
        for p in placed { rowHeights[p.row] = max(rowHeights[p.row], p.size.height) }
        var rowTops: [CGFloat] = []
        var y: CGFloat = 0
        for h in rowHeights { rowTops.append(y); y += h + Self.rowSpacing }
        return placed.map { CGRect(x: $0.x, y: rowTops[$0.row], width: $0.size.width, height: $0.size.height) }
    }
}

/// Places the phase names with `PhaseTrackGeometry.labelFrames`. A name wider than the track wraps inside it.
struct PhaseLabelsLayout: Layout {
    let geometry: PhaseTrackGeometry

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let sizes = subviews.map { v -> CGSize in
            let ideal = v.sizeThatFits(.unspecified)
            return ideal.width <= width ? ideal : v.sizeThatFits(ProposedViewSize(width: width, height: nil))
        }
        return geometry.labelFrames(sizes: sizes, width: width)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, f) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            v.place(at: CGPoint(x: bounds.minX + f.minX, y: bounds.minY + f.minY), proposal: ProposedViewSize(f.size))
        }
    }
}
