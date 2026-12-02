import CoachingPresentation
import SwiftUI

/// "Campo de busca" (`687:2321`): 44 pt, fundo/elevado, radius 22, the search icon and "Buscar treino ou exercício".
struct HistorySearchField: View {
    @Binding var query: String
    var body: some View {
        HStack(spacing: 10) {
            RMIconView(.buscar, size: 16).foregroundStyle(RM.Palette.textoTerciario).accessibilityHidden(true)
            TextField("", text: $query, prompt: Text(L.t("history.search")).foregroundStyle(RM.Palette.textoTerciario))
                .font(RMTextStyle.corpo.font).foregroundStyle(RM.Palette.textoPrimario)
                .textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.search)
                .accessibilityIdentifier("history-search")
        }
        .padding(.leading, 14).padding(.trailing, 16)
        .frame(minHeight: 44)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// "Filtros" (`687:2326`): chips 8 pt apart, the chosen one in agora, the others fundo/elevado-2; the row scrolls sideways.
struct HistoryFilterChips: View {
    @Binding var selection: HistoryFilter
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HistoryFilter.allCases) { f in
                    Button { selection = f } label: {
                        Text(L.t("history.filter." + f.rawValue)).rmText(.rotulo, selection == f ? RM.Palette.agoraSobre : RM.Palette.textoPrimario)
                            .lineLimit(1).fixedSize()
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(selection == f ? RM.Palette.agora : RM.Palette.fundoElevado2, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selection == f ? [.isSelected, .isButton] : .isButton)
                    .accessibilityIdentifier("history-filter-" + f.rawValue)
                }
            }
        }
        .scrollClipDisabled()
    }
}

/// "Desde o início do plano" (`687:2341`): up to two load changes between comparable records and the complete past weeks.
struct HistorySinceStartView: View {
    let since: HistorySinceStart
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L.t("history.since")).rmText(.micro, RM.Palette.textoTerciario)
                Spacer(minLength: 8)
                Text(L.f(since.weeksSoFar == 1 ? "history.since.span.one" : "history.since.span", Fmt.dayMonthShort(since.start), "\(since.weeksSoFar)"))
                    .rmText(.micro, RM.Palette.textoTerciario)
            }
            HStack(alignment: .top, spacing: 12) {
                ForEach(since.loads, id: \.exerciseId) { l in
                    cell(l.name, value: l.loadText, unit: l.unitText, arrow: l.delta == 0 ? nil : (l.delta > 0 ? .chevronCima : .chevronBaixo),
                         note: L.f("history.since.was", Fmt.number(l.first.top, fraction: 1), "\(l.reps)"))
                }
                if since.pastWeeks > 0 {
                    cell(L.t("history.since.weeks"), value: "\(since.completeWeeks)", unit: L.f("history.since.of", "\(since.pastWeeks)"), arrow: nil,
                         note: L.t("history.since.weeks.note"))
                }
            }
            if !since.loads.isEmpty { Text(L.t("history.since.note")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history-since")
    }

    private func cell(_ title: String, value: String, unit: String, arrow: RMIcon?, note: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).rmText(.detalhe, RM.Palette.textoSecundario).lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).rmText(.numeroM).lineLimit(1).fixedSize()
                Text(unit).rmText(.detalhe, RM.Palette.textoSecundario).lineLimit(1)
                if let arrow { RMIconView(arrow, size: 14).foregroundStyle(arrow == .chevronCima ? RM.Palette.positivo : RM.Palette.textoSecundario) }
            }
            Text(note).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// One week of the list (`687:2369`): the header (dates, counts, phase and done minutes, the week in marks) and the days, newest first.
struct HistoryWeekSection: View {
    let section: HistoryDigest.Section
    let totalWeeks: Int
    let firstBeforePlan: Bool
    let title: (LoggedEntry) -> String
    let open: (LoggedEntry) -> Void

    static func label(_ s: HistoryDigest.Section, firstBeforePlan: Bool) -> String {
        let range = HistoryDigest.range(s.start)
        switch s.kind {
        case .current: return L.f("history.section.current", range)
        case .past: return L.f("history.section.week", "\((s.weekIndex ?? 0) + 1)", range)
        case .outside: return firstBeforePlan ? L.f("history.section.beforePlan", range) : range
        }
    }

    private var headline: String? {
        guard let c = section.dueAndDone, c.due > 0 else { return nil }
        return L.f(section.kind == .current ? "history.week.dueDone" : "history.week.done", "\(c.done)", "\(c.due)")
    }
    private var subtitle: String? {
        switch section.kind {
        case .current:
            let base = L.f("plan.week.title", "\((section.weekIndex ?? 0) + 1)", "\(totalWeeks)")
            return section.ahead > 0 ? base + " · " + L.f("history.week.ahead", "\(section.ahead)") : base
        case .past:
            let s = section.summary
            let parts = [L.code("phase", section.phase),
                         s.flatMap { $0.runDoneMinutes > 0 ? L.f("history.week.run", Fmt.minutes($0.runDoneMinutes)) : nil },
                         s.flatMap { $0.strengthDoneMinutes > 0 ? L.f("history.week.strength", Fmt.minutes($0.strengthDoneMinutes)) : nil }].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .outside(let before):
            guard section.allImported else { return nil }
            return L.t(before && firstBeforePlan ? "history.section.imported.beforePlan" : "history.section.imported")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Self.label(section, firstBeforePlan: firstBeforePlan)).rmText(.micro, RM.Palette.textoTerciario)
                    if let headline { Text(headline).rmText(.subtitulo) }
                    if let subtitle { Text(subtitle).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let s = section.summary {
                    HStack(spacing: 5) { ForEach(s.days, id: \.date) { DayMark(day: $0).frame(width: 10, height: 46) } }
                        .accessibilityHidden(true)
                }
            }
            .padding(.top, 26).padding(.bottom, 6)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("history-section-\(section.id)")
            ForEach(section.days, id: \.date) { d in
                RMDivider()
                HStack(alignment: .top, spacing: 12) {
                    VStack(spacing: 3) {
                        Text(Fmt.weekdayShort(d.date)).rmText(.micro, RM.Palette.textoTerciario).lineLimit(1).fixedSize()
                        Text(Fmt.dayNumber(d.date)).rmText(.numeroS).lineLimit(1).fixedSize()
                    }
                    .frame(minWidth: 36)
                    .accessibilityElement(children: .combine)
                    HistoryDayMark(entries: d.entries).frame(width: 10, height: 46)
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(d.entries) { e in
                            Button { open(e) } label: { HistoryRow(entry: e, title: title(e)) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("history-row-\(e.eventId)")
                        }
                    }
                }
                .padding(.vertical, 14)
            }
        }
    }
}

/// "Marca do dia" of a Histórico day (`687:2389`): what the record keeps, run above the line and strength below, solid when done or partial
/// (what the athlete did, #186) and an outline when reported as not done, the same rule as the week band's `DayMark`; the height follows the
/// logged duration (up to 30 min, 31 to 60, more than 60). Decorative.
struct HistoryDayMark: View {
    let entries: [LoggedEntry]
    var body: some View {
        VStack(spacing: 2) {
            mark("RUN", RM.Palette.corrida, radius: 3).frame(maxHeight: .infinity, alignment: .bottom)
            Rectangle().fill(RM.Palette.linhaBase).frame(width: 10, height: 1)
            mark("STRENGTH", RM.Palette.forca, radius: 1.5).frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityHidden(true)
    }
    /// Solid when the record keeps every session of the sport that day as done or partial (`HistoryLogged`; the rule of `DayMark`).
    static func filled(_ entries: [LoggedEntry]) -> Bool { !entries.isEmpty && entries.allSatisfy { $0.logged != .notDone } }
    static func height(minutes: Double?) -> CGFloat { guard let m = minutes else { return 10 }; return m <= 30 ? 8 : m <= 60 ? 14 : 20 }
    @ViewBuilder private func mark(_ sport: String, _ color: Color, radius: CGFloat) -> some View {
        let rows = entries.filter { $0.sport?.raw == sport }
        if !rows.isEmpty {
            let done = Self.filled(rows)
            let minutes = rows.filter { $0.logged != .notDone }.compactMap(\.minutes).reduce(0, +)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(done ? color : .clear)
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(done ? .clear : color, lineWidth: 1.5))
                .frame(width: 6, height: Self.height(minutes: done ? minutes : nil))
        }
    }
}
