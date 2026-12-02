import Accessibility
import CoachingPresentation
import SwiftUI

/// Hoje (Figma page 20; reference frame `880:4257` "Dia duplo · sem relógio (sem sono e VFC)"). Sleep, HRV and weather are not in V1
/// (`notInV1`, no WeatherKit source): their places close without a gap. No time of day is shown (Day-Based Training, #147). The focused
/// day (#146, `575:2151`) is this screen's own state: it starts at today, and looking at another day changes nothing in the plan.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    var openProfile: () -> Void
    var openSession: (PlannedSession) -> Void
    var startSession: (PlannedSession) -> Void
    var openChanges: () -> Void
    var openReadiness: () -> Void
    /// Opens scrolled to the week strip or the race card (the Debug `-route today/week` of #98 and `today/race` of #122, for captures below
    /// the fold). Nil in every other launch.
    var scrollTo: TodayAnchor?
    /// Called once the scroll is done, so the owner clears `scrollTo` (a later return to Hoje opens at the top, QRE P3).
    var scrolled: () -> Void = {}
    /// The day the athlete tapped in the strip (#146); nil = the default (today).
    @State private var focus: String?
    /// The session of today the athlete tapped on a double day (#147 B): it takes the highlight and the start; nil = the one drawn on top.
    @State private var selected: String?
    /// #192 A: "Toque no outro treino para começar por ele" shows, discreetly, until the athlete's first pick of the day (no modal, no
    /// tutorial).
    @State private var picked = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let plan = model.plan {
            let content = TodayContent.build(plan: plan, logged: model.logged, presentation: model.presentation, weekPlan: model.weekPlan,
                                             paused: [.outsideV1Scope, .clinicalHumanRequired].contains(model.globalGate),
                                             focus: focus, selected: selected, startability: model.startability(of:))
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header(content)
                    hero(content)
                    banner(plan, paused: content.paused)
                    WeekPanels(days: content.days, label: content.weekLabel, onSelect: { tap($0, content) },
                               onFocus: content.paused ? nil : { setFocus($0) }, choosing: content.choosing,
                               nextBlocked: content.next != nil && content.startability != .startable)
                        .padding(.top, 22)
                        .id(TodayAnchor.week)
                    if let s = content.summary {
                        Text(s).rmText(.detalhe, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.top, 6).padding(.horizontal, RM.Space.gutter)
                    }
                    if content.pickHint && !picked && model.globalGate == nil {
                        Text(L.t("today.pick.hint")).rmText(.detalhe, RM.Palette.textoTerciario).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.top, 2).padding(.horizontal, RM.Space.gutter).accessibilityIdentifier("today-pick-hint")
                    }
                    actions(content)
                    if let race = content.race { raceCard(race, content: content).padding(.top, 28).padding(.horizontal, RM.Space.gutter).id(TodayAnchor.race) }
                    // #175 A (`1791:4888`): before the plan's first day the entry is "Algo mudou antes de começar?", closed behind
                    // `PreStartSafetyGate` until #161 (QRE #187 P1-2): before the start Hoje shows the date and the way to the Plano only.
                    let notStarted = PlanStart.notStarted(plan) != nil
                    if !notStarted || PreStartSafetyGate.isOpen {
                        VStack(spacing: 16) {
                            RMDivider()
                            Button(action: openChanges) { ChevronRow(title: L.t(notStarted ? "today.changed.title.beforeStart" : "today.changed.title"),
                                                                     detail: L.t("today.changed.detail")) }
                                .buttonStyle(.plain).accessibilityIdentifier("today-changed")
                        }
                        .padding(.top, 22).padding(.horizontal, 24)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .background(alignment: .top) { RMGlow(color: Self.glowColor(content)) }
            .overlay(alignment: .top) { StatusBarShade(glow: Self.glowColor(content)) }
            .accessibilityIdentifier("screen-today")
            .onChange(of: plan.today) { focus = nil; selected = nil; picked = false }
            // QRE #167 P3: a hold or a host gate clears the focus, so it never comes back by itself when the hold ends.
            .onChange(of: content.paused) { _, paused in if paused { focus = nil; selected = nil } }
            .task(id: scrollTo) {
                guard let scrollTo else { return }
                proxy.scrollTo(scrollTo, anchor: .top)
                scrolled()
            }
            }
        }
    }

    /// The light of the next session's sport; neutral when nothing may start (a hold or a host gate, #99) or nothing is planned today.
    static func glowColor(_ c: TodayContent) -> Color {
        guard !c.paused else { return RM.Palette.luzNeutra }
        if c.awayFromToday { return c.days.first { $0.isFocused }?.marks.first?.sport.glow ?? RM.Palette.luzNeutra }   // `575:2152`
        return (c.next?.sport ?? c.days.first { $0.isToday }?.marks.first?.sport)?.glow ?? RM.Palette.luzNeutra
    }

    /// A tap on today's other session still to do moves the highlight and the start to it (#147 B; #192 A, Founder comment 7333135338);
    /// any other card opens its session, as before. VoiceOver hears the start's new destination.
    private func tap(_ m: TodayContent.Mark, _ c: TodayContent) {
        guard c.choosing, m.status == .planned, m.session.date == model.plan?.today else { return openSession(m.session) }
        let pick = { selected = m.session.id; picked = true }
        if reduceMotion { pick() } else { withAnimation(.snappy(duration: 0.25), pick) }
        AccessibilityNotification.Announcement(L.f("today.start", m.title.lowercased(with: Fmt.locale))).post()
    }

    /// Today itself, or no day in this week, is the default focus (nil).
    private func setFocus(_ date: String?) {
        let target = date == model.plan?.today ? nil : date
        if reduceMotion { focus = target } else { withAnimation(.snappy(duration: 0.3)) { focus = target } }
    }

    private func header(_ c: TodayContent) -> some View {
        HStack {
            Text(c.header).rmText(.micro, RM.Palette.textoSecundario).lineLimit(2).minimumScaleFactor(0.9)
            Spacer()
            if c.awayFromToday {   // `575:2169` "Voltar para hoje"
                Button { setFocus(nil) } label: {
                    Text(L.t("today.focus.back")).rmText(.rotulo, RM.Palette.agoraSobre)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(RM.Palette.agora, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                .accessibilityIdentifier("today-back-to-today")
            }
            Button(action: openProfile) { FocusRingAvatar(initials: model.initials) }
                .buttonStyle(.plain)
                .accessibilityLabel(L.t("profile.open"))
                .accessibilityIdentifier("open-profile")
        }
        .padding(.top, 6).padding(.horizontal, RM.Space.gutter)
    }

    private func hero(_ c: TodayContent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let at = c.signalAt {   // Figma `805:448` "Sinal informado · …"
                Text(L.f("today.signal", at)).rmText(.micro, RM.Palette.textoTerciario).accessibilityIdentifier("today-signal")
            }
            (Text(c.heroLead).foregroundColor(RM.Palette.textoTerciario) + Text(c.heroLead.isEmpty || c.heroRest.isEmpty ? c.heroRest : " " + c.heroRest))
                .rmText(.manchete)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("today-headline")
            if let body = c.body { Text(body).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.top, 16).padding(.horizontal, RM.Space.gutter)
    }

    @ViewBuilder private func banner(_ plan: PlanView, paused: Bool) -> some View {
        let banners = TodayContent.banners(plan: plan, gate: model.globalGate)
        if !banners.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(banners.enumerated()), id: \.offset) { _, b in bannerView(b, plan, paused: paused) }
            }
            .padding(.top, 16).padding(.horizontal, RM.Space.gutter)
        }
    }

    @ViewBuilder private func bannerView(_ banner: TodayBanner, _ plan: PlanView, paused: Bool) -> some View {
        switch banner {
        case .urgentHold where HoldPanel.layoutAvailable():
            HoldPanel(plan: plan, guidance: .urgentCare, declareReady: openReadiness)
        case .urgentHold:
            // #73 rendering, translated (QRE P1, #99): while the #99 copy is pending translation in this locale.
            UrgentCareBanner(reportKept: true, actionTitle: L.t("state.blocked.action"), action: openReadiness, announceKey: UrgentCareBanner.key(for: plan))
                .accessibilityIdentifier("banner-blocked")
        case .gate(let gate):
            gateBanner(gate)
        case .state(.blocked) where HoldPanel.layoutAvailable():
            HoldPanel(plan: plan, guidance: plan.clinicalGuidance ?? .professionalAssessment, declareReady: openReadiness)
        case .state(.blocked):
            StateBanner(tone: .safety, icon: .pausa, title: L.t("state.blocked.title"), message: L.t("state.blocked.body.interim"),
                        actionTitle: L.t("state.blocked.action"), action: openReadiness)
                .accessibilityIdentifier("banner-blocked")
        case .state(.pendingConfirmation) where plan.pending != nil && !paused:
            // #163 I12 (`575:1713`): the proposal inline, before and after, answered here. Never under a hold or a host gate that starts
            // nothing (QRE #167 P3): then the earlier banner stays and nothing is accepted from Hoje.
            let pending = plan.pending!
            PendingChangeCard(viewModel: PendingChangeViewModel(decisionId: pending.decisionId, writer: model.writer, reload: { [model] in await model.load() }),
                              changes: PendingChangeViewModel.changes(model.presentation, today: plan.today), today: plan.today)
                .id(pending.decisionId)
        case .state(.pendingConfirmation):
            StateBanner(tone: .milestone, icon: .marco, title: L.t("state.pending.title"), message: L.t("state.pending.body"),
                        actionTitle: changesAction(plan).map { _ in L.t("state.pending.action") }, action: changesAction(plan))
        case .state(.returning):
            StateBanner(tone: .neutral, icon: .repetir, title: L.t("state.returning.title"), message: L.t("state.returning.body"))
        case .state(.needsInput):
            StateBanner(tone: .neutral, icon: .lista, title: L.t("state.needsInput.title"), message: L.t("state.needsInput.body"),
                        actionTitle: changesAction(plan).map { _ in L.t("state.needsInput.action") }, action: changesAction(plan))
        case .state:
            EmptyView()
        }
    }

    /// QRE #187 P2-A: a banner offers "Algo mudou?" only where it may open (`PlanStart.changesOpen`); before the start with the gate closed it
    /// has no action rather than an inert one.
    private func changesAction(_ plan: PlanView?) -> (() -> Void)? { PlanStart.changesOpen(plan) ? openChanges : nil }

    @ViewBuilder private func gateBanner(_ gate: NotStartableReason) -> some View {
        switch gate {
        case .outsideV1Scope:
            StateBanner(tone: .safety, icon: .cadeado, title: L.t("state.outsideScope.title"), message: L.t("state.outsideScope.body.interim"))
                .accessibilityIdentifier("banner-outside-scope")
        case .screenRequired:
            StateBanner(tone: .safety, icon: .lista, title: L.t("state.screenRequired.title"), message: L.t("state.screenRequired.body"),
                        actionTitle: changesAction(model.plan).map { _ in L.t("state.screenRequired.action") }, action: changesAction(model.plan))
        case .clockUntrusted:
            StateBanner(tone: .neutral, icon: .relogio, title: L.t("state.clock.title"), message: L.t("reason.CLOCK_UNTRUSTED"))
        default:
            StateBanner(tone: .safety, icon: .cadeado, title: L.t("today.notStartable"), message: L.t("reason." + gate.rawValue))
        }
    }

    private func actions(_ c: TodayContent) -> some View {
        VStack(spacing: 10) {
            if let f = c.focusAction {
                if f.primary {
                    PrimaryActionButton(f.title, icon: .lista) { openSession(f.session) }.accessibilityIdentifier("today-focus-view")
                } else {
                    SecondaryPillButton(f.title, icon: .lista) { openSession(f.session) }.accessibilityIdentifier("today-focus-view")
                }
            }
            if let next = c.next {
                let startable = c.startability == .startable && !model.isLoading
                PrimaryActionButton(L.f("today.start", next.title.lowercased(with: Fmt.locale)), fill: next.sport.action, textColor: next.sport.actionText,
                                    enabled: startable) { startSession(next.session) }
                    .accessibilityIdentifier("today-start")
                if case .notStartable(let r) = c.startability, model.globalGate == nil {
                    Text(L.t("reason." + r.rawValue)).rmText(.detalhe, RM.Palette.textoSecundario).frame(maxWidth: .infinity)
                        .accessibilityIdentifier("today-start-reason")
                }
                SecondaryPillButton(L.t("today.viewSession"), icon: .lista) { openSession(next.session) }
                    .accessibilityIdentifier("today-view-session")
            }
        }
        .padding(.top, 14).padding(.horizontal, RM.Space.gutter)
    }

    private func raceCard(_ r: TodayContent.Race, content c: TodayContent) -> some View {
        RMCard {
            HStack {
                HStack(spacing: 8) {
                    RMIconView(.prova, size: 16).foregroundStyle(RM.Palette.textoSecundario)
                    Text(r.title).rmText(.rotulo, RM.Palette.textoSecundario)
                }
                Spacer()
                if let d = r.daysLeft { Text(d).rmText(.rotulo, RM.Palette.marco) }
            }
            if let range = r.range {
                VStack(alignment: .leading, spacing: 2) {
                    Text(range).rmText(.numeroL).accessibilityLabel(range)
                    if let cap = r.estimateCaption { Text(cap).rmText(.detalhe, RM.Palette.textoSecundario) }
                }
                RangeBar(low: r.low, high: r.high)
                if let base = r.base { Text(base).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
                Text(L.t("today.race.notPromise")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(L.t("today.race.unavailable")).rmText(.detalhe, RM.Palette.textoSecundario)
            }
            if let phase = c.phaseName {
                RMDivider()
                HStack(alignment: .firstTextBaseline) {
                    Text(phase).rmText(.subtitulo)
                    Spacer()
                    if let w = c.phaseWeek { Text(w).rmText(.detalhe, RM.Palette.textoSecundario) }
                }
                PhaseTrack(phases: c.phases)
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("today-race")
    }
}

/// "Faixa da estimativa": the range is the message (range first, central never alone). No goal marker: the goal is not in the contract.
struct RangeBar: View {
    let low: String?, high: String?
    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(RM.Palette.fundoTrilho).frame(height: 6)
                    Capsule().fill(RM.Palette.corrida).frame(width: g.size.width * 0.8, height: 6).offset(x: g.size.width * 0.1)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 14)
            HStack {
                if let low { Text(low).rmText(.detalhe, RM.Palette.textoTerciario) }
                Spacer()
                if let high { Text(high).rmText(.detalhe, RM.Palette.textoTerciario) }
            }
            .padding(.horizontal, 8)
        }
        .accessibilityHidden(true)
    }
}

/// Where Hoje can open scrolled to (the Debug routes `today/week` and `today/race`).
enum TodayAnchor: Hashable {
    case week, race
}
