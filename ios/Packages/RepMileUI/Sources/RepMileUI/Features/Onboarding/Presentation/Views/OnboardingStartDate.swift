import SwiftUI

/// 11b "Quando você quer começar?" (#178 A, canonical `1789:2706` nada escolhido, `1789:2814` Hoje, `1789:2920` Escolher data, `1789:3124`
/// limite de 4 semanas): three choices in one group, none marked until the athlete taps one; "Escolher data" opens the month calendar right
/// below, on the screen (no sheet). The line under the group says how week 1 runs. The engine counts the plan's weeks from the chosen day
/// (replay `i178-start-date-replay.mjs`): week 1 is a full week from the start, so no line here calls it shorter (the frames' "mais curta"
/// is not what the engine does; reported to the orchestrator).
struct OnboardingStartDateStep: View {
    @Bindable var vm: OnboardingViewModel
    /// The calendar's month (`YYYY-MM`); nil = the picked day's month, else the window's first.
    @State private var month: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OBQuestion(stage: 2, title: L.t("ob.startDate.title"))
            VStack(spacing: 0) {   // "Escolhas": fundo/elevado, 16 radius, 16 × 2 padding
                ForEach(Array(vm.startOptions.enumerated()), id: \.element.id) { i, option in
                    if i > 0 { RMDivider() }
                    row(option)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 2)
            .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, RM.Space.gutter).padding(.top, 16)
            if vm.draft.startChoice == .custom {
                OBStartCalendar(window: vm.startWindow, picked: vm.draft.startDayChosen, month: $month) { vm.pickStartDay($0) }
                    .padding(.top, 12)
            }
            OBFootnote(text: footnote).accessibilityIdentifier("ob-start-note")
        }
    }

    /// "Para que serve": the rule before a choice; the week 1 the choice gives after it (`1789:2814`, `1789:2920`, `1789:3124`).
    private var footnote: String {
        guard let choice = vm.draft.startChoice else { return L.t("ob.startDate.note") }
        // QRE #187 P3-E: a chosen day that no longer fits is said here; the rows keep naming their own (current) days.
        if let issue = vm.startIssue { return L.t("ob.startDate.issue.\(issue.key)") + " " + L.t("ob.startDate.issue.choose") }
        guard let day = vm.startDay, vm.startIssue == nil, let end = OnboardingDraft.add(6, to: day) else {
            return choice == .custom ? limit ?? L.t("ob.startDate.custom.detail.short") : L.t("ob.startDate.note")
        }
        switch choice {
        case .today: return L.f("ob.startDate.week1.today", OBText.weekdayDayMonth(short: day), OBText.weekdayDayMonth(short: end))
        case .nextMonday: return L.f("ob.startDate.week1.day", OBText.weekdayCommaDayMonth(day), OBText.weekdayCommaDayMonth(end))
        case .custom:
            let week = L.f("ob.startDate.week1.custom", OBText.weekdayCommaDayMonth(day), OBText.weekdayCommaDayMonth(end))
            if let limit, shownMonth == vm.startWindow.last.map({ String($0.prefix(7)) }) { return limit + " " + week }
            return week + " " + L.t("ob.startDate.week1.until")
        }
    }

    /// `1789:3124`: the window's last day and why it is the last (the four weeks, or the race).
    private var limit: String? {
        guard let last = vm.startWindow.last else { return nil }
        let fourWeeks = OnboardingDraft.add(OnboardingDraft.startWindowDays, to: vm.today) == last
        return L.f(fourWeeks ? "ob.startDate.limit" : "ob.startDate.limit.race", OBText.weekdayCommaDayMonth(last))
    }

    private var shownMonth: String? { month ?? vm.draft.startDayChosen.map { String($0.prefix(7)) } ?? vm.startWindow.first.map { String($0.prefix(7)) } }

    private func row(_ o: OnboardingViewModel.StartOption) -> some View {
        let selected = vm.draft.startChoice == o.choice
        return Button { withAnimation(.easeInOut(duration: 0.2)) { vm.chooseStart(o.choice) } } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L.t("ob.startDate.\(o.choice.rawValue)")).rmText(.subtitulo, o.available ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                    Text(detail(o, selected: selected)).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if selected { RMIconView(.check, size: 18).foregroundStyle(RM.Palette.textoPrimario).accessibilityHidden(true) }
            }
            .padding(.vertical, 14).frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!o.available)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("ob-start-\(o.choice.rawValue)")
    }

    /// The row's line: its day ("Ter, 1 dez. A semana 1 vai de hoje a seg, 7 dez." / "Seg, 7 dez. A semana 1 vai de seg, 7 dez a dom, 13 dez." /
    /// "Até ter, 29 dez. O calendário abre aqui mesmo." / the picked "Qui, 3 dez."), or why it cannot be chosen.
    private func detail(_ o: OnboardingViewModel.StartOption, selected: Bool) -> String {
        if let issue = o.issue { return L.t("ob.startDate.issue.\(issue.key)") }
        switch o.choice {
        case .today:
            guard let day = o.day, let end = OnboardingDraft.add(6, to: day) else { return "" }
            return L.f("ob.startDate.today.detail", Fmt.weekdayAndDate(day), OBText.weekdayCommaDayMonth(end))
        case .nextMonday:   // SSCTR: week 1 is always 7 days from the start, so no option is "inteira" and the others shorter
            guard let day = o.day, let end = OnboardingDraft.add(6, to: day) else { return "" }
            return L.f("ob.startDate.nextMonday.detail", Fmt.weekdayAndDate(day), OBText.weekdayCommaDayMonth(day), OBText.weekdayCommaDayMonth(end))
        case .custom:
            if let day = o.day, vm.startIssue == nil { return L.f("ob.startDate.custom.picked", Fmt.weekdayAndDate(day)) }
            return vm.startWindow.last.map { L.f("ob.startDate.custom.detail", OBText.weekdayCommaDayMonth($0)) } ?? L.t("ob.startDate.custom.detail.short")
        }
    }
}

extension StartIssue {
    var key: String {
        switch self {
        case .past: "past"
        case .beyondWindow: "beyondWindow"
        case .raceTooClose: "raceTooClose"
        case .raceBeyondPlan: "raceBeyondPlan"
        }
    }
}

/// "Calendário" of `1789:2920` / `1789:3124`: one month in a card (fundo/elevado, 16 radius), Monday first ("S T Q Q S S D"), the chevrons
/// between the months the window touches (35 % when there is none). Days outside the window (past, after +28, or one the race does not
/// accept) are texto/terciário at 45 % and cannot be tapped; the picked day is the 30 pt texto/primário disc.
struct OBStartCalendar: View {
    let window: [String]
    let picked: String?
    @Binding var month: String?
    let pick: (String) -> Void

    private var months: [String] { Array(Set(window.map { String($0.prefix(7)) })).sorted() }

    var body: some View {
        let all = months, open = Set(window)
        let shown = month.flatMap { all.contains($0) ? $0 : nil } ?? picked.map { String($0.prefix(7)) }.flatMap { all.contains($0) ? $0 : nil } ?? all.first
        let i = shown.flatMap { all.firstIndex(of: $0) } ?? 0
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(shown.map(Self.monthTitle) ?? "").rmText(.subtitulo).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                chevron(.chevronEsquerda, label: L.t("plan.month.prev"), enabled: i > 0) { month = all[i - 1] }
                chevron(.chevronDireita, label: L.t("plan.month.next"), enabled: i + 1 < all.count) { month = all[i + 1] }
            }
            VStack(spacing: 2) {
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { d in
                        Text(OBDays.letter(d)).rmText(.micro, RM.Palette.textoTerciario).frame(maxWidth: .infinity, minHeight: 20).accessibilityHidden(true)
                    }
                }
                let cells = shown.map(Self.cells) ?? []
                ForEach(0..<(cells.count + 6) / 7, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let k = r * 7 + c
                            if k < cells.count, let day = cells[k] { cell(day, open: open.contains(day)) } else { Color.clear.frame(maxWidth: .infinity, minHeight: 30).accessibilityHidden(true) }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, RM.Space.gutter)
        .accessibilityElement(children: .contain).accessibilityIdentifier("ob-start-calendar")
    }

    private func cell(_ day: String, open: Bool) -> some View {
        let on = day == picked
        return Button { pick(day) } label: {
            Text(Fmt.dayNumber(day)).rmText(.rotulo, on ? RM.Palette.fundoApp : open ? RM.Palette.agora : RM.Palette.textoTerciario)
                .opacity(open || on ? 1 : 0.45)
                .frame(width: 30, height: 30)
                .background { if on { Circle().fill(RM.Palette.textoPrimario) } }
                .frame(maxWidth: .infinity, minHeight: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!open)
        .accessibilityLabel(OBText.dateReading(day))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("ob-start-day-\(day)")
    }

    private func chevron(_ icon: RMIcon, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            RMIconView(icon, size: 16).foregroundStyle(RM.Palette.textoPrimario).opacity(enabled ? 1 : 0.35)
                .frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!enabled).accessibilityLabel(label)
    }

    /// "Novembro de 2026".
    static func monthTitle(_ month: String) -> String {
        guard let d = Fmt.day(month + "-01") else { return "" }
        let f = DateFormatter(); f.calendar = Fmt.calendar; f.timeZone = Fmt.utc; f.locale = Fmt.locale
        f.setLocalizedDateFormatFromTemplate("MMMMy")
        return f.string(from: d).capitalizedFirst
    }

    /// The month's days in a Monday-first grid; nil fills the days before the 1st.
    static func cells(_ month: String) -> [String?] {
        guard let first = Fmt.day(month + "-01"), let lead = OnboardingDraft.weekday(month + "-01"),
              let count = Fmt.calendar.range(of: .day, in: .month, for: first)?.count else { return [] }
        return Array(repeating: nil, count: lead) + (0..<count).compactMap { OnboardingDraft.add($0, to: month + "-01") }
    }
}
