import CoachingPresentation
import SwiftUI

/// "Plano / Mês" (Figma 30 `596:1403` current month, `596:1812` another month): one calendar month of the plan, Monday first, navigated
/// month by month with "Voltar para <mês>"; each day marks its sessions (run above the line, strength below; solid done, outlined planned;
/// the race in the milestone colour) and the legend says so.
struct PlanMonthView: View {
    let weeks: [Week]
    let today: String
    let logged: LoggedEntries?
    let weekPlan: [WeekPlanEntry]
    @State private var offset = 0

    private var model: PlanMonthModel { PlanMonthModel(weeks: weeks, today: today, weekPlan: weekPlan, offset: offset) }

    var body: some View {
        let m = model
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                RoundNavButton(icon: .chevronEsquerda, label: L.t("plan.month.prev"), enabled: m.canGoBack) { offset -= 1 }.accessibilityIdentifier("plan-month-prev")
                Spacer()
                VStack(spacing: 2) {
                    Text(m.title).rmText(.subtitulo)
                    if let sub = m.subtitle { Text(sub).rmText(.detalhe, RM.Palette.textoSecundario) }
                }
                .multilineTextAlignment(.center)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("plan-month-title")
                Spacer()
                RoundNavButton(icon: .chevronDireita, label: L.t("plan.month.next"), enabled: m.canGoForward) { offset += 1 }.accessibilityIdentifier("plan-month-next")
            }
            if offset != 0 {
                HStack { Spacer(); ReturnPill(title: L.f("plan.month.back", m.todayMonthName)) { offset = 0 }.accessibilityIdentifier("plan-month-back"); Spacer() }
                    .padding(.top, 12)
            }
            HStack(spacing: 0) {
                ForEach(Array(Fmt.weekdayInitials.enumerated()), id: \.offset) { _, d in
                    Text(d).rmText(.tab, RM.Palette.textoTerciario).frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 24)
            .accessibilityHidden(true)
            VStack(spacing: 14) {
                ForEach(m.rows, id: \.self) { row in
                    // `596:1403`: the current week's row on a rounded band.
                    HStack(spacing: 0) { ForEach(row, id: \.self) { d in cell(d, inMonth: m.isInMonth(d)) } }
                        .padding(.vertical, 6)
                        .background(row.contains(today) ? RM.Palette.fundoElevado : .clear, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityIdentifier(row.contains(today) ? "plan-month-current-week" : "")
                }
            }
            .padding(.top, 14)
            legend.padding(.top, 20)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("plan-month")
    }

    private func cell(_ d: String, inMonth: Bool) -> some View {
        // SKIPPED: taken out of the week by the engine, so no mark and nothing read aloud (QRE #131 P3-3).
        let sessions = weeks.flatMap(\.sessions).filter { $0.date == d && $0.status.raw != "REST" && $0.status.raw != "SKIPPED" }
        let entries = (logged?.entries ?? []).filter { !$0.superseded && !$0.unplanned }
        let done: (PlannedSession) -> Bool = { s in entries.contains { $0.sessionId == s.id && $0.date == s.date && $0.completed } }
        let run = sessions.filter { $0.sport.raw == "RUN" }, strength = sessions.filter { $0.sport.raw == "STRENGTH" }
        let race = run.contains { $0.role.raw == "RACE" }
        return VStack(spacing: 6) {
            Text(Fmt.dayNumber(d)).rmText(.rotulo, d == today ? RM.Palette.agoraSobre : inMonth ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                .lineLimit(1).minimumScaleFactor(0.4)
                .frame(width: 28, height: 28).background(d == today ? RM.Palette.agora : .clear, in: Circle())
            // Days outside the plan's weeks carry no mark at all (never a rest dash: nothing was planned there).
            VStack(spacing: 2) {
                if inPlan(d) {
                    markRow(run, color: race ? RM.Palette.marco : RM.Palette.corrida, width: 6, height: race ? 24 : nil, done: done).frame(height: 24, alignment: .bottom)
                    Rectangle().fill(RM.Palette.linhaBase).frame(width: 12, height: 1)
                    markRow(strength, color: RM.Palette.forca, width: 6, height: 8, done: done).frame(height: 8, alignment: .top)
                } else {
                    Color.clear.frame(width: 12, height: 35)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .opacity(inMonth ? 1 : 0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Fmt.weekdayName(d) + " " + Fmt.dayNumber(d) + (sessions.isEmpty ? "" : ", " + sessions.map { TodayContent.title($0) }.joined(separator: ", ")))
    }

    private func inPlan(_ d: String) -> Bool {
        guard let first = weeks.map(\.startDate).min(), let last = weeks.map(\.startDate).max(), let l = Fmt.day(last),
              let end = Fmt.calendar.date(byAdding: .day, value: 6, to: l) else { return false }
        return d >= first && d <= Fmt.dayString(end)
    }

    /// `height` nil: by the session's duration (the long run is taller), 8 to 20 pt.
    private func markRow(_ rows: [PlannedSession], color: Color, width: CGFloat, height: CGFloat?, done: @escaping (PlannedSession) -> Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(rows, id: \.id) { s in
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(done(s) ? color : .clear)
                    .overlay(RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(done(s) ? .clear : color, lineWidth: 1.5))
                    .frame(width: width, height: height ?? CGFloat(min(20, max(8, (s.prescription?.durationMinutes ?? 30) / 4))))
            }
        }
    }

    private var legend: some View {
        HStack(spacing: 14) {
            // `596:1812` legend: run a dot, strength a block, done solid, planned an outline, the race a tall pill.
            item(L.t("family.RUN")) { Circle().fill(RM.Palette.corrida).frame(width: 8, height: 8) }
            item(L.t("family.STRENGTH")) { RoundedRectangle(cornerRadius: 2).fill(RM.Palette.forca).frame(width: 8, height: 8) }
            item(L.t("plan.legend.done")) { RoundedRectangle(cornerRadius: 2).fill(RM.Palette.textoSecundario).frame(width: 8, height: 8) }
            item(L.t("plan.legend.planned")) { Capsule().strokeBorder(RM.Palette.textoSecundario, lineWidth: 1.5).frame(width: 7, height: 12) }
            item(L.t("plan.legend.race")) { Capsule().fill(RM.Palette.marco).frame(width: 7, height: 12) }
        }
        .accessibilityElement(children: .combine)
    }
    private func item<S: View>(_ t: String, @ViewBuilder _ shape: () -> S) -> some View {
        HStack(spacing: 5) { shape(); Text(t).rmText(.tab, RM.Palette.textoSecundario) }
    }
}

extension Fmt {
    /// "S T Q Q S S D", "M T W T F S S" (Monday first, the plan's week).
    static var weekdayInitials: [String] {
        let f = DateFormatter(); f.locale = locale
        let s = f.veryShortStandaloneWeekdaySymbols ?? []
        return s.isEmpty ? [] : Array(s[1...]) + [s[0]]
    }
}
