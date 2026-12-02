import CoachingPresentation
import IntegrationContracts
import SwiftUI

/// Histórico (Figma `687:2298`) from `loggedEntries` only (GAP-06): search, filter chips, a jump to a week, "Desde o início do plano", sections
/// by plan week with their counts and rows grouped by day. Measured, declared and contested distances stay apart; a conflicted row (or one
/// with more than one athlete voice) shows every voice; `unplannedMerge` says it was not saved as a separate session. No delete (GAP-13).
struct HistoryScreen: View {
    @Environment(AppModel.self) private var model
    @State private var selected: LoggedEntry?
    @State private var filter: HistoryFilter = .all
    @State private var query = ""

    private var kept: [LoggedEntry] { (model.logged?.entries ?? []).filter { !$0.superseded } }
    private var digest: HistoryDigest {
        HistoryDigest(entries: model.logged?.entries ?? [], weeks: model.weeks, logged: model.logged, weekPlan: model.weekPlan, today: model.plan?.today,
                      currentIndex: model.plan?.weekIndex, filter: filter, query: query, title: title)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let d = digest
                    header(d, proxy)
                    if let h = model.healthStatus { HealthStatusRow(status: h).padding(.top, 16) }
                    if kept.isEmpty {
                        VStack(spacing: 16) {
                            RMIllustration.prancheta.image.resizable().scaledToFit().frame(height: 120).accessibilityHidden(true)
                            Text(L.t("history.empty")).rmText(.corpo, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity).padding(.top, 60)
                        .accessibilityIdentifier("history-empty")
                    } else {
                        HistorySearchField(query: $query).padding(.top, 16)
                        HistoryFilterChips(selection: $filter).padding(.top, 12)
                        if filter == .all, query.isEmpty,
                           let s = HistorySinceStart(weeks: model.weeks, logged: model.logged, weekPlan: model.weekPlan, today: model.plan?.today, currentIndex: model.plan?.weekIndex) {
                            HistorySinceStartView(since: s).padding(.top, 24)
                        }
                        ForEach(d.sections) { s in
                            HistoryWeekSection(section: s, totalWeeks: model.plan?.weeks ?? model.weeks.count, firstBeforePlan: d.firstBeforePlanId == s.id,
                                               title: title, open: { selected = $0 })
                                .id(s.id)
                        }
                    }
                }
                .padding(.horizontal, RM.Space.gutter)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .accessibilityIdentifier("screen-history")
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $selected) {
            HistoryDetail(viewModel: HistoryCorrectionViewModel(entry: $0, sessionDate: HistoryCorrectionViewModel.sessionDate(of: $0, in: model.weeks), writer: model.writer, planToday: { [model] in await model.planDayNow() },
                                                                reload: { [model] in await model.load() }, holdGuidance: { [model] in model.plan?.clinicalGuidance }),
                          title: title($0),
                          signs: { [model] in NotFeeling100ViewModel(reader: model.reader, writer: model.writer, planToday: { model.plan?.today },
                                                                     holdGuidance: { model.plan?.clinicalGuidance },
                                                                     planStart: { PlanStart.notStarted(model.plan) }) },
                          signsRoute: { [model] in PlanStart.signsRoute(model.plan) })
        }
    }

    /// `687:2313`: the title and "Botão · plano", which jumps to a week of the list.
    private func header(_ d: HistoryDigest, _ proxy: ScrollViewProxy) -> some View {
        HStack(alignment: .center) {
            Text(L.t("history.title")).rmText(.numeroL).accessibilityAddTraits(.isHeader)
            Spacer()
            if !d.sections.isEmpty {
                Menu {
                    ForEach(d.sections) { s in
                        Button(HistoryWeekSection.label(s, firstBeforePlan: d.firstBeforePlanId == s.id)) { withAnimation { proxy.scrollTo(s.id, anchor: .top) } }
                    }
                } label: {
                    RMIconView(.plano, size: 16).foregroundStyle(RM.Palette.textoPrimario)
                        .frame(width: 36, height: 36).background(RM.Palette.fundoElevado, in: Circle())
                }
                .accessibilityLabel(L.t("history.jump"))
                .accessibilityIdentifier("history-jump")
            }
        }
        .padding(.top, 8)
    }

    func title(_ e: LoggedEntry) -> String {
        if let id = e.sessionId, let s = model.weeks.flatMap(\.sessions).first(where: { $0.id == id && $0.date == e.date }) { return TodayContent.title(s) }
        if e.channels.map(\.raw) == ["DEVICE"] { return L.t("history.deviceRun") }
        return e.sport?.raw == "STRENGTH" ? L.t("history.unplannedStrength") : L.t("history.unplannedRun")
    }
}

/// A distance with whose number it is: measured (device), declared (athlete), contested (athlete's correction of a measurement).
enum DistanceText {
    static func lines(measured: Double?, declared: Double?, contested: ContestedDistanceEntry?, measurement: Code?) -> [String] {
        var out: [String] = []
        if let m = measured { out.append(L.f("history.measured", Fmt.distance(km: m)) + (L.code("history.measurement", measurement).map { " · " + $0 } ?? "")) }
        if let c = contested { out.append(L.f("history.contested", Fmt.distance(km: c.distanceKm)) + (L.code("reason", c.reason).map { " · " + $0 } ?? "")) }
        else if let d = declared { out.append(L.f("history.declared", Fmt.distance(km: d))) }
        return out
    }
}

/// One session of a day (`687:2394`): sport icon and title (with "Importada" when only the device reported it), the detail line, the
/// distances as their voices keep them, and the notes on merged or conflicting reports.
struct HistoryRow: View {
    let entry: LoggedEntry
    let title: String
    var body: some View {
        let sport = Sport(code: entry.sport?.raw ?? "RUN") ?? .run
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 7) {
                    RMIconView(sport.icon, size: 16).foregroundStyle(entry.completed ? sport.color : RM.Palette.negativo)
                    Text(title).rmText(.subtitulo, entry.completed ? RM.Palette.textoPrimario : RM.Palette.textoSecundario)
                    if HistoryDigest.isImported(entry) { TagLabel(text: L.t("history.filter.imported")) }
                }
                let line = HistoryRowDetail.line(entry)
                if !line.isEmpty { Text(line).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
                ForEach(DistanceText.lines(measured: entry.measuredKm, declared: entry.declaredKm, contested: entry.contested, measurement: entry.measurement), id: \.self) {
                    Text($0).rmText(.detalhe, RM.Palette.textoSecundario)
                }
                if entry.unplannedMerge { Text(L.t("history.merged")).rmText(.detalhe, RM.Palette.marco).fixedSize(horizontal: false, vertical: true) }
                if entry.conflicted {
                    Text(L.t(entry.channels.contains { $0.raw == "DEVICE" } ? "history.conflicted" : "history.conflicted.athlete"))
                        .rmText(.detalhe, RM.Palette.marco).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if entry.channels.count > 1 { RMIconView(.relogio, size: 14).foregroundStyle(RM.Palette.textoTerciario).accessibilityHidden(true) }
            RMIconView(.chevronDireita, size: 16).foregroundStyle(RM.Palette.textoTerciario)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Apple Saúde as B can honestly say it (Figma 81 / 20): never "denied"; nothing received is "nada recebido".
struct HealthStatusRow: View {
    let status: HealthIngestStatus
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RMIconView(.relogio, size: 16).foregroundStyle(RM.Palette.textoSecundario)
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("health.title")).rmText(.rotulo)
                if status.lastWorkoutReceivedAt == nil { Text(L.t("health.nothing")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
                if status.queued > 0 { Text(L.f("health.queued", "\(status.queued)")).rmText(.detalhe, RM.Palette.textoSecundario) }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("health-status")
    }
}
