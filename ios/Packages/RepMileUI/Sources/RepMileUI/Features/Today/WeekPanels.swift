import SwiftUI

/// "Semana em painéis" (Figma `880:4283`): one panel per day, the focused day wide; run marks above the baseline (line), strength below
/// (block). Filled = done, soft dashed = planned, white halo = the next session. Marks scale with prescribed or logged minutes (display only).
///
/// Day focus (#146, `575:2151`; #177): the wide panel is the focused day (today by default). A tap on a narrow panel focuses that day: the
/// wide panel shrinks to a narrow one while the tapped one widens, and the strip scrolls the new focus to the centre. The strip scrolls
/// horizontally on its own, so every day of the week can be seen whatever the focus (the narrow panels past the screen's edges, as in
/// `575:2151`, are reached by scrolling). Today keeps its dot (`575:2259`) under its weekday while another day is in focus.
///
/// Large text (#99 H3, Figma `889:515` "Texto grande / Hoje", body +30 %): every measure of the strip grows with the text, by the same
/// factor, up to the frame's × 1.3 (today's panel 247, the others 52, the cards 226 × 161); the text inside grows up to xxxLarge with it.
struct WeekPanels: View {
    let days: [TodayContent.Day]
    let label: String
    var onSelect: (TodayContent.Mark) -> Void = { _ in }
    /// Focus a day (nil: back to the default). Not offered under a hold: then nothing but the hold is in focus.
    var onFocus: ((String) -> Void)?
    /// #192 A: today's sessions to do can be picked; VoiceOver says which one is selected and what a tap on each card does.
    var choosing = false
    /// The highlighted session cannot start (host startability): its card shows the lock, never ▶; the halo stays (visual #188 r2 P3).
    var nextBlocked = false
    @ScaledMetric(relativeTo: .body) private var bodyScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 1 up to Large; the text's own growth above it, up to the Figma's large-text frame (× 1.3).
    static func scale(bodyScale: CGFloat) -> CGFloat { min(max(bodyScale, 1), 1.3) }
    private var k: CGFloat { Self.scale(bodyScale: bodyScale) }

    // Figma geometry (393 pt frame, `880:4283`), times `k`.
    private var height: CGFloat { 340 * k }
    private var panelH: CGFloat { 306 * k }
    private var baseline: CGFloat { 170 * k }
    private var narrow: CGFloat { 40 * k }
    private var gap: CGFloat { 4 * k }
    private var wide: CGFloat { 190 * k }

    private var focusedDate: String? { days.first { $0.isFocused }?.date }

    var body: some View {
        GeometryReader { geo in
            let hasFocus = focusedDate != nil
            // No day in focus (no today in this week): seven equal panels across the width, nothing to scroll.
            let equal = (geo.size.width - 6 * gap) / 7
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: gap) {
                        ForEach(days) { day in
                            panel(day, width: hasFocus ? (day.isFocused ? wide : narrow) : equal).id(day.date)
                        }
                    }
                    .frame(height: height, alignment: .top)
                }
                // The focused panel can sit in the centre at either end of the week (`575:2204` at x = (393 − 190) / 2).
                .contentMargins(.horizontal, hasFocus ? max(0, (geo.size.width - wide) / 2) : 0, for: .scrollContent)
                .scrollDisabled(!hasFocus)
                .onAppear { if let d = focusedDate { proxy.scrollTo(d, anchor: .center) } }
                .onChange(of: focusedDate) { _, d in
                    guard let d else { return }
                    if reduceMotion { proxy.scrollTo(d, anchor: .center) } else { withAnimation(.snappy(duration: 0.3)) { proxy.scrollTo(d, anchor: .center) } }
                }
            }
        }
        // `575:2205`: the baseline crosses the whole screen, over the panels, wherever the strip is scrolled.
        .overlay(alignment: .topLeading) {
            Rectangle().fill(RM.Palette.linhaBase).frame(height: 1).offset(y: baseline).allowsHitTesting(false).accessibilityHidden(true)
        }
        .frame(height: height)
        // The geometry stops at the Figma's × 1.3; the text stops with it.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityElement(children: .contain).accessibilityIdentifier("week-panels")
    }

    /// One day's panel. The same view whether narrow or focused, so a change of focus animates its width (the focused one shrinks, the
    /// tapped one widens) and cross-fades its content, instead of swapping one panel for another.
    private func panel(_ day: TodayContent.Day, width w: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: (day.isFocused ? 20 : 14) * k, style: .continuous)
                .fill(day.isFocused ? RM.Palette.fundoElevado2 : RM.Palette.fundoElevado)
                .frame(width: w, height: panelH)
            if day.isFocused {
                focusedContent(day).transition(.opacity)
            } else if let onFocus {
                Button { onFocus(day.date) } label: { narrowContent(day, width: w) }
                    .buttonStyle(.plain)
                    .accessibilityHint(L.t("today.week.panel.hint"))
                    .accessibilityIdentifier("week-day-" + day.date)
                    .transition(.opacity)
            } else {
                narrowContent(day, width: w).transition(.opacity)
            }
        }
        .frame(width: w, height: height, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        // QRE #190 P3-2: VoiceOver hears which day is in focus.
        .accessibilityAddTraits(day.isFocused ? .isSelected : [])
        .accessibilityIdentifier("week-panel-" + day.date)
    }

    private func barHeight(_ minutes: Double?) -> CGFloat {
        guard let m = minutes else { return 90 * k }
        return min(124, max(90, 90 + CGFloat(m - 40) * 0.85)) * k
    }

    private func narrowContent(_ day: TodayContent.Day, width w: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if day.isRest {
                ZStack {
                    RoundedRectangle(cornerRadius: 14 * k, style: .continuous).fill(RM.Palette.fundoElevado).frame(width: 28 * k, height: 28 * k)
                    RMIconView(.descanso, size: 16 * k).foregroundStyle(RM.Palette.textoTerciario)
                }
                .offset(x: (w - 28 * k) / 2, y: baseline - 14 * k)
            }
            ForEach(day.marks) { m in
                bar(m).offset(x: (w - 32 * k) / 2, y: m.sport == .run ? baseline - 4 * k - barHeight(m.minutes) : baseline + 5 * k)
            }
            Text(Fmt.weekdayShort(day.date)).rmText(.rotulo, day.isToday ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                .fixedSize()
                .frame(width: w)
                .offset(y: 318 * k)
            if day.isToday {   // `575:2259`: where today is while another day is in focus.
                Circle().fill(RM.Palette.textoPrimario).frame(width: 6, height: 6).offset(x: (w - 6) / 2, y: 334 * k)
            }
        }
        .frame(width: w, height: height, alignment: .topLeading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dayLabel(day))
        .accessibilityAddTraits(onFocus != nil ? .isButton : [])
    }

    private func bar(_ m: TodayContent.Mark) -> some View {
        let done = m.status == .done
        return VStack(spacing: 1) {
            if done { RMIconView(.check, size: 12 * k).foregroundStyle(m.sport.onFilled) }
            if m.status == .held { RMIconView(.pausa, size: 12 * k).foregroundStyle(RM.Palette.textoTerciario) }
            else if m.status == .missed { RMIconView(.fechar, size: 12 * k).foregroundStyle(RM.Palette.negativo) }
            else if let minutes = m.minutes {
                Text(Fmt.minutes(minutes)).rmText(.numeroXS, done ? m.sport.onFilled : m.sport.color)
                Text(L.t("common.min")).rmText(.tab, done ? m.sport.onFilled : m.sport.color)
            }
        }
        .padding(.top, 8 * k)
        .frame(width: 32 * k, height: barHeight(m.minutes), alignment: .top)
        .background {
            let shape = RoundedRectangle(cornerRadius: 10 * k, style: .continuous)
            if done { shape.fill(m.sport.filled) }
            else if m.status == .held { HeldPill.fill(shape) }
            else if m.status == .missed { shape.fill(RM.Palette.negativoSuave).overlay(shape.strokeBorder(RM.Palette.negativo, lineWidth: 1.5)) }
            else { shape.fill(m.sport.soft).overlay(shape.strokeBorder(m.sport.color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))) }
        }
    }

    private func focusedContent(_ day: TodayContent.Day) -> some View {
        ZStack(alignment: .topLeading) {
            Text(label).rmText(.micro, RM.Palette.textoSecundario).lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 8 * k).frame(width: wide).offset(y: 14 * k)
            if day.isRest {
                VStack(spacing: 6) {
                    RMIconView(.descanso, size: 24 * k).foregroundStyle(RM.Palette.textoSecundario)
                }
                .frame(width: wide).offset(y: baseline - 12 * k)
            }
            ForEach(day.marks) { m in
                let top: CGFloat = (m.sport == .run ? 42 : 174) * k
                // QRE #188 r3 P3: a held card ("Pausado") starts and opens nothing (the tap never opened anything under a hold): it is no
                // button, so VoiceOver does not announce one.
                Group {
                    if m.status == .held { card(m) } else { Button { onSelect(m) } label: { card(m) }.buttonStyle(PressableStyle()) }
                }
                    .offset(x: 8 * k, y: top)
                    .accessibilityAddTraits(choosing && day.isToday && m.status == .next ? .isSelected : [])
                    .accessibilityHint(choosing && day.isToday && m.status == .planned ? L.t("today.card.hint.pick")
                                       : choosing && day.isToday && m.status == .next ? L.t("today.card.hint.open") : "")
                    .accessibilityIdentifier("today-card-\(m.session.id)")
                if m.status == .next {
                    RoundedRectangle(cornerRadius: 20 * k, style: .continuous).strokeBorder(RM.Palette.agora, lineWidth: 2)
                        .frame(width: 182 * k, height: 132 * k).offset(x: 4 * k, y: top - 4 * k).allowsHitTesting(false)
                }
            }
            Text(Fmt.weekdayShort(day.date) + " " + Fmt.dayNumber(day.date)).rmText(.rotulo).fixedSize().frame(width: wide).offset(y: 318 * k)
        }
        .frame(width: wide, height: height, alignment: .topLeading)
    }

    private func card(_ m: TodayContent.Mark) -> some View {
        let filled = m.status == .done || m.status == .next
        let held = m.status == .held
        let fg = filled ? m.sport.onFilled : RM.Palette.textoPrimario
        let sub = filled ? m.sport.onFilled.opacity(0.9) : RM.Palette.textoSecundario
        let accent = filled ? m.sport.onFilled : held ? RM.Palette.textoSecundario : m.sport.color
        let done = m.status == .done
        return VStack(alignment: .leading, spacing: 0) {
            if done {
                // `508:149` "Feito": the state in a fundo/app pill (check + label, texto/primário), the sport's icon on the right.
                HStack(spacing: 6 * k) {
                    HStack(spacing: 5 * k) {
                        RMIconView(.check, size: 13 * k)
                        Text(m.label).rmText(.micro, RM.Palette.textoPrimario).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(RM.Palette.textoPrimario)
                    .padding(.leading, 7 * k).padding(.trailing, 10 * k).padding(.vertical, 4 * k)
                    .background(RM.Palette.fundoApp, in: Capsule())
                    Spacer(minLength: 0)
                    RMIconView(m.sport.icon, size: 16 * k).foregroundStyle(accent)
                }
            } else {
                HStack(spacing: 6 * k) {
                    RMIconView(held ? .pausa : m.sport.icon, size: 16 * k)
                    Text(m.label).rmText(.micro, accent).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    if m.status == .next { RMIconView(nextBlocked ? .cadeado : .play, size: 14 * k) }
                }
                .foregroundStyle(accent)
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 1) {
                Text(m.title).rmText(.titulo, fg).lineLimit(1).minimumScaleFactor(0.7)
                ForEach(m.details, id: \.self) { Text($0).rmText(.detalhe, sub).lineLimit(1).minimumScaleFactor(0.8) }
            }
        }
        .padding(12 * k)
        .frame(width: 174 * k, height: 124 * k, alignment: .topLeading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 16 * k, style: .continuous)
            if filled { shape.fill(m.sport.filled) } else if held { HeldPill.fill(shape) } else {
                shape.fill(m.sport.soft).overlay(shape.strokeBorder(m.sport.color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
            }
            // Visual #188 P2-B (`508:149`): a done card is muted, never the highlighted one's look: the sport fill at 60 % (below) with the
            // large check ("Marca de feito", 14 %) behind its text.
            if done {
                RMIconView(.check, size: 136 * k).foregroundStyle(m.sport.onFilled).opacity(0.14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).offset(x: 62 * k, y: 8 * k).accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16 * k, style: .continuous))
        .opacity(done ? 0.6 : 1)
        .accessibilityElement(children: .combine)
    }

    private func dayLabel(_ day: TodayContent.Day) -> String {
        let name = (day.isToday ? L.t("today.week.label") + ", " : "") + Fmt.weekdayName(day.date)
        guard !day.isRest else { return name + ", " + L.t("today.hero.rest") }
        return name + ", " + day.marks.map { m in
            [m.title, m.minutes.map { L.f("common.minutes", Fmt.minutes($0)) }, m.label]
                .compactMap { $0 }.joined(separator: " ")
        }.joined(separator: "; ")
    }

    static func statusText(_ s: TodayContent.Mark.Status) -> String {
        switch s {
        case .done: L.t("today.card.done")
        case .missed: L.t("today.card.missed")
        case .held: L.t("today.card.paused")
        case .next: L.t("today.card.today")   // only today has a next session; never "Próxima" beside another of today (#147 B)
        case .planned: L.t("today.card.planned")
        }
    }
}

/// A session held while nothing may start (#99, Figma 72 `805:437` "Em espera"): no fill, a dashed texto/terciario outline at 24 %, 1.5 pt;
/// never a sport colour. The pause glyph of the card is the art's `805:445`/`805:446` "Pausa".
enum HeldPill {
    static func fill<S: InsettableShape>(_ shape: S) -> some View {
        shape.strokeBorder(RM.Palette.textoTerciario.opacity(0.24), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3.6, 5.4]))
    }
}
