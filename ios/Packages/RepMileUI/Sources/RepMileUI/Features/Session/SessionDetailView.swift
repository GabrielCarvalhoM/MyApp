import CoachingPresentation
import SwiftUI

/// Treino planejado (Figma page 31; run reference `643:317` "longão de 80 min", strength `662:…` "Corpo inteiro"). Steps, effort and pace only
/// from `PresentationSnapshot.runSession(for:)` (FND-ABC-05); loads only from `prescription.load` with no suggested number (GAP-10); "Anterior"
/// from `loggedEntries`. Engine English text (reason, instructions) is never shown; the "Por que este treino" and "Como fazer" blocks wait
/// for reviewed copy by code.
struct SessionDetailView: View {
    @Environment(AppModel.self) private var model
    let session: PlannedSession
    var onStart: (PlannedSession) -> Void = { _ in }
    var onCantThisDay: (PlannedSession) -> Void = { _ in }
    /// The readiness declaration, the only way back from a hold: required, so a held session never shows a silent button (QRE #131 P2-6).
    let onReadiness: () -> Void
    /// The tab the detail was opened from ("‹ Hoje", "‹ Plano"; Figma 31 navigation).
    let backTitle: String
    @Environment(\.dismiss) private var dismiss

    private var sport: Sport { Sport(code: session.sport.raw) ?? .run }
    private var startability: Startability { model.startability(of: session) }
    /// No plan read (QRE #183 P1) counts as paused: a hold cannot be ruled out, so no prescription and no start.
    private var paused: Bool { model.planUnverified || model.plan?.hold != nil || [.outsideV1Scope, .clinicalHumanRequired].contains(model.globalGate) }
    private var entry: LoggedEntry? { model.logged?.entries.first { !$0.unplanned && $0.sessionId == session.id && $0.date == session.date && !$0.superseded } }
    private var done: LoggedEntry? { entry?.completed == true ? entry : nil }
    /// The athlete's own "not done" (`645:807`): a record row with `completed == false` and no minutes, never inferred from absence. A
    /// stop with minutes is not "não feito" (the engine reads it as partial): it shows the recorded minutes only (FD-3 interim, #135).
    private var missed: Bool { entry?.completed == false && (entry?.minutes ?? 0) <= 0 }
    private var stopped: LoggedEntry? { entry?.completed == false && (entry?.minutes ?? 0) > 0 ? entry : nil }
    /// A clinical hold (`645:749`): the exit is the readiness declaration. Other persistent gates keep their own banner.
    private var held: Bool { model.plan?.hold != nil }
    /// #175 A: before the plan's first day no session of it can start, whatever its date (the host's startability is not asked to say so).
    private var notStartedFrom: String? { PlanStart.notStarted(model.plan) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if !paused, let p = session.prescription {
                    if sport == .run { SessionRunDetail(session: session, prescription: p, notice: notice) } else { SessionStrengthDetail(session: session, prescription: p, notice: notice) }
                } else if model.plan?.clinicalGuidance == .urgentCare {
                    // #73: a hold at URGENT_CARE_ADVISED shows its level here too, never only "nothing to start".
                    UrgentCareBanner(reportKept: true, announceKey: model.plan.map(UrgentCareBanner.key(for:))).padding(.top, 20)
                        .accessibilityIdentifier("session-urgent")
                } else if held {
                    SessionHeldView(sport: sport, onReadiness: onReadiness)
                } else {
                    StateBanner(tone: .safety, icon: model.planUnverified ? .cadeado : .pausa,
                                title: L.t(model.planUnverified ? "state.opError.title" : "state.blocked.title"),
                                message: L.t(model.planUnverified ? "reason.RECORD_UNAVAILABLE" : "today.hero.paused.rest"))
                        .padding(.top, 20)
                }
                // QRE #187 P2-2: before the plan's first day nothing of it moves either (the reason sits by the start button).
                if !paused, notStartedFrom == nil, session.executable, entry == nil {
                    SecondaryPillButton(L.t("session.cantThisDay"), icon: .relogio) { onCantThisDay(session) }
                        .padding(.top, 24).accessibilityIdentifier("session-cant-this-day")
                }
            }
            .padding(.horizontal, RM.Space.gutter)
            .padding(.bottom, 140)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("screen-session")
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { startBar }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    HStack(spacing: 4) { RMIconView(.chevronEsquerda, size: 18); Text(backTitle).rmText(.subtitulo) }
                        .foregroundStyle(RM.Palette.textoPrimario)
                }
                .accessibilityLabel(L.f("common.backTo", backTitle))
                .accessibilityIdentifier("session-back")
            }
        }
        .toolbarBackground(RM.Palette.fundoApp, for: .navigationBar)
    }

    // MARK: header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            // `645:749`: under a hold the sport label is neutral.
            HStack(spacing: 6) {
                RMIconView(sport.icon, size: 14)
                Text(TodayContent.title(session)).rmText(.rotulo, held ? RM.Palette.textoSecundario : sport.color)
            }
            .foregroundStyle(held ? RM.Palette.textoSecundario : sport.color)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(held ? RM.Palette.fundoElevado2 : sport.soft, in: Capsule())
            .modifier(StateChips(chips: chips))
            if held {
                Text(L.t("session.held.title")).rmText(.numeroXL, RM.Palette.textoSecundario).accessibilityIdentifier("session-held")
            } else if let m = done?.minutes ?? stopped?.minutes ?? (paused ? nil : session.prescription?.durationMinutes) {
                Text(L.f("common.minutes", Fmt.minutes(m))).rmText(.numeroXL).accessibilityIdentifier("session-duration")
            }
            Text(subtitle).rmText(.detalhe, RM.Palette.textoSecundario)
            if done != nil {
                Label { Text(L.t("session.done")).rmText(.rotulo, RM.Palette.positivo) } icon: { RMIconView(.check, size: 14).foregroundStyle(RM.Palette.positivo) }
            }
        }
        .padding(.top, 8)
    }

    private var subtitle: String {
        var parts = [Fmt.longDay(session.date).replacingOccurrences(of: " · ", with: ", ")]
        if let plan = model.plan {
            let week = (model.weeks.first { w in w.sessions.contains { $0.id == session.id && $0.date == session.date } }?.index ?? plan.weekIndex)
            parts.append(L.f("session.week", "\(week + 1)", "\(plan.weeks)"))
            if let phase = L.code("phase", model.weekPlan?.weeks.first { $0.index == week }?.phase) { parts.append(phase) }
        }
        return parts.joined(separator: " · ")
    }

    /// The state labels next to the sport label (`645:807` "Não feito", `645:1407` "Provisória", `645:749` "Sem prescrição").
    private var chips: [String] {
        if held { return [L.t("session.chip.noPrescription")] }
        if missed { return [L.t("today.card.missed")] }
        if session.projected { return [L.t("session.chip.provisional")] }
        return []
    }

    private var notice: AnyView? {
        if missed {
            return AnyView(NoticeCard(icon: .fechar, iconColor: RM.Palette.negativo, label: L.t("today.card.missed"), title: L.t("session.missed.title"),
                                      detail: L.t(PendingDecisions.correctPastSessionHere ? "session.missed.body" : "session.missed.body.short"))
                .accessibilityIdentifier("session-missed"))
        }
        if session.projected {
            return AnyView(NoticeCard(icon: .relogio, label: L.t("session.chip.provisional"), title: L.t("session.provisional.title"),
                                      detail: L.t("session.provisional.body")).accessibilityIdentifier("session-provisional"))
        }
        return nil
    }

    // MARK: start

    private var startBar: some View {
        VStack(spacing: 6) {
            if entry == nil, !paused {
                PrimaryActionButton(L.f("today.start", TodayContent.title(session).lowercased(with: Fmt.locale)), fill: sport.action, textColor: sport.actionText,
                                    enabled: notStartedFrom == nil && model.canStart(session)) { if notStartedFrom == nil { onStart(session) } }
                    .accessibilityIdentifier("session-start")
                if let start = notStartedFrom, let today = model.plan?.today {
                    Text(PlanStart.sentence(start: start, today: today)).rmText(.detalhe, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .rmGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityIdentifier("session-start-reason")
                } else if case .notStartable(let r) = startability {
                    // #145: the caption sits on its own native glass, never on a full-width opaque footer.
                    Text(L.t("reason." + r.rawValue)).rmText(.detalhe, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .rmGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .accessibilityIdentifier("session-start-reason")
                }
            }
        }
        // #145 (Founder): the CTA floats over the content with no plate behind it; the inset keeps the last section reachable above it.
        .padding(.horizontal, RM.Space.gutter).padding(.top, 8).padding(.bottom, 8)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// The 3 × 2 (or fewer, closing without gaps) metric grid of a session header. At accessibility text sizes one column (no Figma frame):
/// a prescribed value is never truncated nor scaled down, and a label never breaks inside a word.
struct MetricGrid: View {
    struct Item: Hashable { let value: String; let label: String }
    let items: [Item]
    @Environment(\.dynamicTypeSize) private var typeSize
    static func columns(for size: DynamicTypeSize) -> Int { size.isAccessibilitySize ? 1 : size >= .xxxLarge ? 2 : 3 }
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .topLeading), count: Self.columns(for: typeSize)), alignment: .leading, spacing: 16) {
            ForEach(Array(items.enumerated()), id: \.element) { n, i in
                VStack(alignment: .leading, spacing: 2) {
                    Text(i.value).rmText(.numeroS).fixedSize(horizontal: false, vertical: true)
                    Text(i.label).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("session-metric-\(n)")
            }
        }
    }
}
