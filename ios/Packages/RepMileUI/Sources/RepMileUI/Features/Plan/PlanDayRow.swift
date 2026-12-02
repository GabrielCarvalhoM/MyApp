import CoachingPresentation
import SwiftUI

/// One day of "Dia a dia" (Figma 30 `509:188`…`509:340`, states from `592:109`): the date, the day mark (run above, strength below), the
/// planned sessions with their state, and the unplanned sessions the record keeps. Touch and hold offers "Não posso neste dia" (GAP-09).
struct DayRow: View {
    let day: WeekSummary.Day
    let today: String
    let presentation: PresentationSnapshot?
    var open: (PlannedSession) -> Void
    var cantThisDay: (PlannedSession) -> Void
    @Environment(AppModel.self) private var model
    /// QRE #187 P2-2: before the plan's first day "Não posso neste dia" is not offered (nothing of the plan moves or starts yet).
    private var notStarted: Bool { PlanStart.notStarted(model.plan) != nil }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            // `509:189`: 36 pt wide at the default size; it widens with large text instead of clipping the weekday or the number.
            VStack(spacing: 3) {
                Text(Fmt.weekdayShort(day.date)).rmText(.micro, day.date == today ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                    .lineLimit(1).fixedSize()
                Text(Fmt.dayNumber(day.date)).rmText(.numeroS, day.date == today ? RM.Palette.agoraSobre : RM.Palette.textoPrimario)
                    .lineLimit(1).fixedSize()
                    .padding(.horizontal, day.date == today ? 6 : 0)
                    .frame(minWidth: 30, minHeight: day.date == today ? 30 : 20)
                    .background(day.date == today ? RM.Palette.agora : .clear, in: Capsule())
            }
            .frame(minWidth: 36)
            .fixedSize()
            DayMark(day: day).frame(width: 10, height: 46)
            if day.isRest {
                VStack(alignment: .leading, spacing: 1) {
                    Label { Text(L.t("plan.rest.title")).rmText(.subtitulo, RM.Palette.textoSecundario) } icon: { RMIconView(.descanso, size: 16).foregroundStyle(RM.Palette.textoTerciario) }
                        .labelStyle(TightLabel())
                    Text(L.t("plan.rest.detail")).rmText(.detalhe, RM.Palette.textoSecundario)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(day.rows, id: \.session.id) { r in
                        Button { open(r.session) } label: { row(r) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("plan-session-\(r.session.id)")
                            .contextMenu {
                                if r.session.executable, r.entry == nil, !notStarted {
                                    Button { cantThisDay(r.session) } label: { Text(L.t("session.cantThisDay")) }
                                }
                            }
                    }
                    ForEach(day.unplanned, id: \.eventId) { e in unplannedRow(e) }
                }
            }
        }
        .padding(.vertical, 14)
    }

    private func row(_ r: WeekSummary.Row) -> some View {
        let s = r.session
        let sport = Sport(code: s.sport.raw) ?? .run
        let detail: String
        switch r.state {
        case .done: detail = r.entry.map { PlanRowDetail.done(s, $0) } ?? ""
        case .missed: detail = L.t("plan.row.missed")
        case .noRecord: detail = L.t("plan.row.noRecord")
        // Taken out of the week by the engine: no dose shown, no label invented (no Figma frame names this row; FD-4).
        case .skipped, .elapsed: detail = ""
        // Only what the record keeps (its own minutes); no label, no check, no cross (FD-3 interim, #135).
        case .stopped: detail = r.entry?.minutes.map { L.f("common.minutes", Fmt.minutes($0)) } ?? ""
        case .planned, .next:
            let base = PlanRowDetail.planned(s, presentation: presentation)
            // Day-Based Training (#147, Founder 17/11): the day is the unit; no time of day is prescribed or shown.
            detail = base
        }
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 7) {
                    RMIconView(sport.icon, size: 16).foregroundStyle(sport.color)
                    Text(TodayContent.title(s)).rmText(.subtitulo, [.missed, .skipped, .elapsed].contains(r.state) ? RM.Palette.textoSecundario : RM.Palette.textoPrimario)
                    if s.projected { TagLabel(text: L.t("plan.projected")) }
                }
                if !detail.isEmpty { Text(detail).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            switch r.state {
            case .done: RMIconView(.check, size: 16).foregroundStyle(RM.Palette.positivo).accessibilityLabel(L.t("today.card.done"))
            case .missed: RMIconView(.fechar, size: 16).foregroundStyle(RM.Palette.negativo).accessibilityLabel(L.t("today.card.missed"))
            case .next: TagLabel(text: L.t("plan.next"), strong: true)
            case .noRecord, .skipped, .elapsed, .stopped, .planned: EmptyView()
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func unplannedRow(_ e: LoggedEntry) -> some View {
        let sport = Sport(code: e.sport?.raw ?? "") ?? .run
        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 7) {
                    RMIconView(sport.icon, size: 16).foregroundStyle(sport.color)
                    Text(L.t(sport == .run ? "plan.row.freeRun" : "history.unplannedStrength")).rmText(.subtitulo)
                }
                Text(PlanRowDetail.unplanned(e)).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if e.completed { RMIconView(.check, size: 16).foregroundStyle(RM.Palette.positivo).accessibilityLabel(L.t("today.card.done")) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plan-unplanned-\(e.eventId)")
    }
}

/// "Marca do dia · corrida acima, força abaixo" (`509:192`): a run mark above the line and a strength block below, solid when the record
/// keeps the session as done or as a partial log (`stopped`: what the athlete did, #186; the same rule as `HistoryDayMark`), outlined when it
/// is still planned or reported as not done. Decorative: the row says the same in words.
struct DayMark: View {
    let day: WeekSummary.Day
    var body: some View {
        let rows = day.rows.filter { $0.state != .skipped }
        let runs = rows.filter { $0.session.sport.raw == "RUN" }, strength = rows.filter { $0.session.sport.raw == "STRENGTH" }
        VStack(spacing: 2) {
            mark(runs, run: true).frame(maxHeight: .infinity, alignment: .bottom)
            Rectangle().fill(RM.Palette.linhaBase).frame(width: 10, height: 1)
            mark(strength, run: false).frame(maxHeight: .infinity, alignment: .top)
        }
        .accessibilityHidden(true)
    }
    /// Solid when every session of the sport that day is kept as done or partial.
    static func filled(_ rows: [WeekSummary.Row]) -> Bool { !rows.isEmpty && rows.allSatisfy { $0.state == .done || $0.state == .stopped } }
    @ViewBuilder private func mark(_ rows: [WeekSummary.Row], run: Bool) -> some View {
        if let r = rows.first {
            let done = Self.filled(rows)
            let color = run ? RM.Palette.corrida : RM.Palette.forca
            RoundedRectangle(cornerRadius: run ? 3 : 1.5, style: .continuous)
                .fill(done ? color : .clear)
                .overlay(RoundedRectangle(cornerRadius: run ? 3 : 1.5, style: .continuous).strokeBorder(done ? .clear : color, lineWidth: 1.5))
                .frame(width: 6, height: r.session.prescription?.durationMinutes.map { min(20, max(8, $0 / 5)) } ?? 10)
        }
    }
}

/// Icon and title 7 pt apart, as the Figma title rows.
struct TightLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 7) { configuration.icon; configuration.title } }
}
