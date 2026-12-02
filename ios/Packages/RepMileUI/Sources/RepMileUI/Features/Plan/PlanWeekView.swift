import CoachingPresentation
import SwiftUI

/// The week segment of the Plano: header and navigation, the week's notice (provisional ahead, `592:480`), the double-lane ring with its
/// reading (current `509:115`, past `592:820`, ahead `592:480`), "Dia a dia", the footnote and the phases card.
struct PlanWeekView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var weekIndex: Int?
    var openSession: (PlannedSession) -> Void
    var cantThisDay: (PlannedSession) -> Void

    private var planIndex: Int? { model.plan?.weekIndex }
    private var current: Int { weekIndex ?? planIndex ?? 0 }
    private var total: Int { model.plan?.weeks ?? model.weeks.count }
    private var week: Week? { model.allWeeksWithCurrent.first { $0.index == current } }
    private var entry: WeekPlanEntry? { model.weekPlan?.weeks.first { $0.index == current } }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.top, 20)
            if let planIndex, current != planIndex {
                HStack { Spacer(); ReturnPill(title: L.t("plan.week.back")) { weekIndex = nil }.accessibilityIdentifier("plan-week-back"); Spacer() }
                    .padding(.top, 12)
            }
            if let w = week {
                let s = WeekSummary(week: w, logged: model.logged, weekPlan: entry, today: model.plan?.today ?? "", currentIndex: planIndex)
                if s.timing == .ahead {
                    NoticeCard(icon: .relogio, label: L.t("plan.ahead.label"), title: L.f("plan.ahead.title", Fmt.weekdayShort(w.startDate).lowercased(with: Fmt.locale) + " " + Fmt.dayNumber(w.startDate)),
                               detail: L.t("plan.ahead.body"))
                        .padding(.top, 16).accessibilityIdentifier("plan-week-ahead")
                }
                summary(s).padding(.top, 24)
                Text(L.t("plan.days")).rmText(.micro, RM.Palette.textoTerciario).padding(.top, 26)
                VStack(spacing: 0) {
                    ForEach(Array(s.days.enumerated()), id: \.element.date) { i, d in
                        DayRow(day: d, today: model.plan?.today ?? "", presentation: model.presentation, open: openSession, cantThisDay: cantThisDay)
                        if i < s.days.count - 1 { RMDivider() }
                    }
                }
                HStack(alignment: .top, spacing: 10) {
                    RMIconView(.ajustes, size: 14).foregroundStyle(RM.Palette.textoTerciario).padding(.top, 2)
                    Text(L.t(s.timing == .past ? "plan.past.footnote" : "plan.moveHint")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 14)
                .accessibilityIdentifier(s.timing == .past ? "plan-week-past" : "plan-move-hint")
                // `509:351` "Fases até a prova": the weeks up to the race week, as on Fases.
                PhasesChart(entries: PlanPhasesModel.toRace(model.weekPlan?.weeks ?? [], weeks: model.allWeeksWithCurrent), current: planIndex ?? 0, logged: model.logged, weeks: model.allWeeksWithCurrent).padding(.top, 16)
            } else {
                Text(L.t("plan.unavailable")).rmText(.corpo, RM.Palette.textoSecundario).padding(.top, 24)
            }
        }
    }

    private var header: some View {
        HStack {
            RoundNavButton(icon: .chevronEsquerda, label: L.t("plan.week.prev"), enabled: current > 0) { weekIndex = current - 1 }.accessibilityIdentifier("plan-week-prev")
            Spacer()
            VStack(spacing: 2) {
                // "Semana 3 de 8 · Construção"; when it does not fit one line, the phase goes under it without the "·".
                let title = L.f("plan.week.title", "\(current + 1)", "\(total)"), phase = L.code("phase", entry?.phase)
                ViewThatFits(in: .horizontal) {
                    Text([title, phase].compactMap { $0 }.joined(separator: " · ")).rmText(.subtitulo).lineLimit(1).fixedSize()
                    VStack(spacing: 0) {
                        Text(title).rmText(.subtitulo)
                        if let phase { Text(phase).rmText(.subtitulo) }
                    }
                }
                if let w = week { Text(Fmt.weekRange(w.startDate)).rmText(.detalhe, RM.Palette.textoSecundario) }
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("plan-week-title")
            Spacer()
            RoundNavButton(icon: .chevronDireita, label: L.t("plan.week.next"), enabled: current + 1 < total) { weekIndex = current + 1 }.accessibilityIdentifier("plan-week-next")
        }
    }

    private func summary(_ s: WeekSummary) -> some View {
        let ahead = s.timing == .ahead
        return VStack(spacing: 20) {
            let ring = DoubleLaneRing(runProgress: s.runProgress, done: s.doneSessions, total: s.totalSessions,
                                      strengthSessions: s.strengthTotal, strengthDone: s.strengthDone, ahead: ahead)
                .frame(width: 190, height: 150)
            let readings = VStack(alignment: .leading, spacing: 14) {
                    reading(label: L.t("family.RUN"), mark: AnyView(Capsule().fill(RM.Palette.corrida).frame(width: 22, height: 8)),
                            value: Fmt.minutes(ahead ? s.runPlannedMinutes : s.runDoneMinutes),
                            unit: ahead ? L.t("plan.minutesPlanned") : L.f("plan.run.ofMinutes", Fmt.minutes(s.runPlannedMinutes)),
                            note: ahead ? L.f("plan.run.sessions", "\(s.runSessions)")
                                : s.timing == .past ? L.f("plan.run.sessionsOf", "\(s.runDone)", "\(s.runSessions)")
                                : s.todayRunMinutes.map { L.f("plan.run.today", Fmt.minutes($0)) })
                    reading(label: L.t("family.STRENGTH"),
                            // One block per strength session, as the ring (QRE #190 P3-3); one neutral block when the week has none, at most five.
                            mark: AnyView(HStack(spacing: 2) { ForEach(0..<min(max(s.strengthTotal, 1), 5), id: \.self) { _ in RoundedRectangle(cornerRadius: 1).fill(s.strengthTotal == 0 ? RM.Palette.fundoTrilho : RM.Palette.forca).frame(width: 6, height: 8) } }),
                            value: ahead ? Fmt.minutes(s.strengthPlannedMinutes) : "\(s.strengthDone)",
                            unit: ahead ? L.t("plan.minutesPlanned") : L.f("plan.strength.ofSessions", "\(s.strengthTotal)"),
                            note: ahead ? L.f("plan.strength.sessions", "\(s.strengthTotal)")
                                : L.f("plan.strength.minutes", Fmt.minutes(s.strengthDoneMinutes), Fmt.minutes(s.strengthPlannedMinutes)))
            }
            // `509:149`: the ring beside its reading; at large text sizes (no Figma frame for Plano) the reading goes under the ring.
            // `509:149` / `592:480`: the reading beside the ring (it wraps there if it must); under the ring only at accessibility sizes.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 16) { ring.frame(maxWidth: .infinity); readings }
            } else {
                HStack(spacing: 20) { ring; readings.frame(maxWidth: .infinity, alignment: .leading) }
            }
            VStack(spacing: 8) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) { timeLabel(ahead); Spacer(minLength: 8); timeValue(s, ahead: ahead) }
                    VStack(alignment: .leading, spacing: 2) { timeLabel(ahead); timeValue(s, ahead: ahead) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(RM.Palette.fundoTrilho)
                        Capsule().fill(RM.Palette.textoSecundario).frame(width: g.size.width * CGFloat(!ahead && s.plannedMinutes > 0 ? min(1, s.doneMinutes / s.plannedMinutes) : 0))
                    }
                }
                .frame(height: 6)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("plan-summary")
    }

    private func timeLabel(_ ahead: Bool) -> some View {
        Text(L.t(ahead ? "plan.time.planned" : "plan.time.title")).rmText(.detalhe, RM.Palette.textoSecundario)
    }
    private func timeValue(_ s: WeekSummary, ahead: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(Fmt.hoursMinutes(ahead ? s.plannedMinutes : s.doneMinutes)).rmText(.numeroS)
            if !ahead { Text(L.f("plan.time.of", Fmt.hoursMinutes(s.plannedMinutes))).rmText(.detalhe, RM.Palette.textoSecundario) }
        }
    }

    private func reading(label: String, mark: AnyView, value: String, unit: String, note: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) { mark; Text(label).rmText(.rotulo, RM.Palette.textoSecundario) }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value).rmText(.numeroM)
                Text(unit).rmText(.detalhe, RM.Palette.textoSecundario)
            }
            if let note { Text(note).rmText(.detalhe, RM.Palette.textoTerciario) }
        }
    }
}

extension Fmt {
    /// "9 a 15 de novembro"; across two months "26 out a 1 nov" (Figma `509:144`, `596:2125`).
    static func weekRange(_ startDate: String) -> String {
        guard let start = day(startDate), let end = calendar.date(byAdding: .day, value: 6, to: start) else { return "" }
        let endString = dayString(end)
        if calendar.component(.month, from: start) == calendar.component(.month, from: end) {
            return L.f("plan.week.rangeSameMonth", dayNumber(startDate), dayNumber(endString), monthName(startDate))
        }
        return L.f("plan.week.range", dayMonthShort(startDate), dayMonthShort(endString))
    }
    /// "26 out", "1 nov" (day and the short stand-alone month, as the Figma week ranges).
    static func dayMonthShort(_ s: String) -> String {
        guard let d = day(s) else { return "" }
        if locale.language.languageCode?.identifier == "en" { return formatted(d, "MMM d") }   // "Nov 12"
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = utc; f.locale = locale
        let month = f.shortStandaloneMonthSymbols[calendar.component(.month, from: d) - 1].replacingOccurrences(of: ".", with: "")
        return dayNumber(s) + " " + month.lowercased(with: locale)
    }
    /// "Qua 12 nov" (Figma 50 `531:1630`); English "Wed Nov 12".
    static func weekdayDayMonth(_ s: String) -> String {
        guard let d = day(s) else { return "" }
        if locale.language.languageCode?.identifier == "en" { return formatted(d, "EEE MMM d") }
        return weekdayShort(s) + " " + dayMonthShort(s)
    }
    /// "novembro", "November" (stand-alone month name in the app's language).
    static func monthName(_ s: String) -> String {
        guard let d = day(s) else { return "" }
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = utc; f.locale = locale
        return f.standaloneMonthSymbols[calendar.component(.month, from: d) - 1]
    }
}
