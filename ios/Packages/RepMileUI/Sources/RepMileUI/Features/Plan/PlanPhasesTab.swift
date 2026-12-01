import CoachingPresentation
import SwiftUI

/// "Plano / Fases · plano inteiro" (Figma 30 `596:2125`): the plan to the race (`596:2149`), the volume card (`596:2153`), one section per
/// phase with its weeks (`596:2207` …), the race row (`596:2330`) and "Como o plano avança" (`596:2345`). Display only (`PlanPhasesModel`).
/// "Mudanças no plano" (`596:2361`) is absent: the app has no plan-changes screen to open yet (#176, listed).
struct PlanPhasesTab: View {
    let model: PlanPhasesModel
    let entries: [WeekPlanEntry]
    let current: Int
    let logged: LoggedEntries?
    let weeks: [Week]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.top, 24)
            PhasesChart(entries: entries, current: current, logged: logged, weeks: weeks, title: L.t("plan.phases.volume"), legend: false)
                .padding(.top, 20)
            ForEach(Array(model.sections.enumerated()), id: \.offset) { _, s in section(s).padding(.top, 28) }
            howItAdvances.padding(.top, 28)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("plan-phases-tab")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let race = model.raceEyebrow { Text(race).rmText(.micro, RM.Palette.textoTerciario).accessibilityIdentifier("plan-phases-race") }
            (Text(model.headlineLead).foregroundColor(RM.Palette.textoSecundario) + Text(model.headlineRest.map { " " + $0 } ?? ""))
                .rmText(.manchete)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("plan-phases-headline")
            if !model.intro.isEmpty {
                Text(model.intro).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("plan-phases-intro")
            }
        }
    }

    private func section(_ s: PlanPhasesModel.Section) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(s.eyebrow).rmText(.micro, RM.Palette.textoTerciario)
            if let name = s.name {
                HStack(spacing: 10) {
                    Text(name).rmText(.titulo).accessibilityAddTraits(.isHeader)
                    if s.current { TagLabel(text: L.t("plan.phases.now.tag"), strong: true) }
                }
                .padding(.top, 6)
            }
            if let about = s.about { Text(about).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true).padding(.vertical, 6) }
            ForEach(Array(s.weeks.enumerated()), id: \.element.index) { i, w in
                if i > 0 { RMDivider() }
                weekRow(w)
            }
            if let race = s.race { RMDivider(); raceRow(race) }
        }
        .accessibilityElement(children: .contain)
    }

    private func weekRow(_ w: PlanPhasesModel.WeekRow) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(w.label).rmText(.numeroS, w.state == .current ? RM.Palette.textoPrimario : RM.Palette.textoSecundario)
                .lineLimit(1).fixedSize().frame(minWidth: 36, alignment: .leading)
            WeekMark(run: w.run, strength: w.strength).frame(width: 10, height: 46)
            VStack(alignment: .leading, spacing: 1) {
                Text(w.range).rmText(.subtitulo)
                if !w.detail.isEmpty { Text(w.detail).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            switch w.state {
            case .complete: RMIconView(.check, size: 16).foregroundStyle(RM.Palette.positivo).accessibilityLabel(L.t("today.card.done"))
            case .current: TagLabel(text: L.t("plan.phases.inProgress"), strong: true)
            case .provisional: Text(L.t("plan.phases.provisional")).rmText(.detalhe, RM.Palette.textoTerciario)
            case .past, .unknown: EmptyView()
            }
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plan-phases-week-\(w.index)")
    }

    private func raceRow(_ r: PlanPhasesModel.Race) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(r.day).rmText(.numeroS, RM.Palette.textoSecundario).lineLimit(1).fixedSize().frame(minWidth: 36, alignment: .leading)
            Capsule().fill(RM.Palette.marco).frame(width: 10, height: 46)
            VStack(alignment: .leading, spacing: 1) {
                Text(r.title).rmText(.subtitulo)
                Text(r.detail).rmText(.detalhe, RM.Palette.textoSecundario)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RMIconView(.prova, size: 16).foregroundStyle(RM.Palette.marco)
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plan-phases-race-row")
    }

    /// "Como o plano avança" (`596:2345`): the Figma's three lines, as written.
    private var howItAdvances: some View {
        RMCard {
            Text(L.t("plan.phases.how.title")).rmText(.micro, RM.Palette.textoTerciario)
            ForEach(1...3, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(RM.Palette.textoTerciario).frame(width: 4, height: 4).alignmentGuide(.firstTextBaseline) { $0[.bottom] + 4 }
                    Text(L.t("plan.phases.how.\(i)")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plan-phases-how")
    }
}

/// "Marca · corrida acima, força abaixo" of a whole week (`596:2218`): run above the line, strength below; solid when the record keeps
/// every planned session of that sport as done, outlined while any is still to come. Decorative: the row says the same in words.
struct WeekMark: View {
    let run: PlanPhasesModel.Mark, strength: PlanPhasesModel.Mark
    var body: some View {
        VStack(spacing: 2) {
            mark(run, color: RM.Palette.corrida, height: 18, radius: 3).frame(maxHeight: .infinity, alignment: .bottom)
            Rectangle().fill(RM.Palette.linhaBase).frame(width: 10, height: 1)
            mark(strength, color: RM.Palette.forca, height: 12, radius: 1.5).frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityHidden(true)
    }
    @ViewBuilder private func mark(_ m: PlanPhasesModel.Mark, color: Color, height: CGFloat, radius: CGFloat) -> some View {
        if m != .none {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            shape.fill(m == .done ? color : .clear)
                .overlay(shape.strokeBorder(m == .done ? .clear : color, lineWidth: 1.5))
                .frame(width: 6, height: height)
        }
    }
}
