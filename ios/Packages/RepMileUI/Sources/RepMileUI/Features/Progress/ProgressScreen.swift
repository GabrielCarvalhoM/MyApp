import CoachingPresentation
import SwiftUI

/// Progresso (Figma `728:68`, Geral · plano atual): tabs Geral / Corrida / Força and the period ("Plano atual", the only period the record
/// covers: 12 weeks and 12 months need history beyond the plan, K35). Geral: the plan so far, constancy, planned and done minutes with the
/// time split, the capacity range for the plan's race and the main loads. Corrida (`729:478`, partial): the capacity range, the estimates by
/// distance and the results the athlete ran. Força (`730:748`, partial): every main load and the sets by muscle. Hidden in V1: watch signals
/// (`notInV1`), "Mapa híbrido" (GAP-25), time in zone (C10). The plan-scenario forecast is in no Progresso frame and is not shown.
/// #208: every card drawn is always on screen, with the record's value (zero included) or its empty state (`ProgressCardStates`).
struct ProgressScreen: View {
    enum Tab: String, CaseIterable { case general, run, strength }

    @Environment(AppModel.self) private var model
    @State private var tab: Tab
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `tab`: the tab shown first (Geral; the Debug `-route progress/…` may open another, as Plano's segments).
    init(tab: Tab = .general) { _tab = State(initialValue: tab) }

    private var digest: ProgressDigest {
        ProgressDigest(weeks: model.weeks, logged: model.logged, weekPlan: model.weekPlan, today: model.plan?.today, currentIndex: model.plan?.weekIndex,
                       totalWeeks: model.plan?.weeks)
    }
    /// #208: each card's value or empty state, decided once (pure, `ProgressCardStates`).
    private func states(_ d: ProgressDigest) -> ProgressCardStates {
        ProgressCardStates(digest: d, weeks: model.weeks, entries: model.logged?.entries ?? [], readings: model.presentation?.readings, paused: paused)
    }
    /// A hold, a block or a run-safety gate (nil plan included: fail closed): counts and empty states promise nothing (QRE #213 P1).
    private var paused: Bool { model.unplannedRunGate != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(L.t("progress.title")).rmText(.numeroL).padding(.top, 8).accessibilityAddTraits(.isHeader)
                HStack(spacing: 8) {
                    ProgressTabs(selection: $tab)
                    Spacer(minLength: 0)
                    ProgressPeriodMenu()
                }
                .padding(.top, 16)
                switch tab {
                case .general: general
                case .run: run
                case .strength: strength
                }
            }
            .padding(.horizontal, RM.Space.gutter)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier("screen-progress")
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if reduceMotion { drawn = true } else { withAnimation(.easeOut(duration: 0.9).delay(0.15)) { drawn = true } } }
    }

    @ViewBuilder private var general: some View {
        let d = digest, st = states(d)
        if !d.weeks.isEmpty {
            ProgressSummaryCards(d: d, paused: paused)
            ProgressConstancy(d: d, paused: paused)
            ProgressPlannedDone(d: d, split: st.split, drawn: drawn).padding(.top, 24)
        }
        if let c = st.capacity { ProgressCapacityCard(capacity: c, more: { tab = .run }) }
        ProgressLoadsCard(state: st.loads.map { Array($0.prefix(3)) }, more: { tab = .strength }).padding(.top, 24)
    }

    @ViewBuilder private var run: some View {
        let st = states(digest)
        if let c = st.capacity { ProgressCapacityCard(capacity: c) }
        ProgressEstimatesCard(state: st.estimates).padding(.top, 24)
        ProgressResultsCard(state: st.results).padding(.top, 16)
    }

    @ViewBuilder private var strength: some View {
        let st = states(digest)
        ProgressLoadsCard(state: st.loads).padding(.top, 20)
        ProgressStrengthExposureCard(state: st.exposure).padding(.top, 16)
    }
}

/// `728:93`: Geral / Corrida / Força, the chosen one in agora inside a fundo/elevado capsule (as Plano's segments).
struct ProgressTabs: View {
    @Binding var selection: ProgressScreen.Tab
    var body: some View {
        HStack(spacing: 2) {
            ForEach(ProgressScreen.Tab.allCases, id: \.self) { t in
                Button { selection = t } label: {
                    Text(L.t("progress.tab." + t.rawValue)).rmText(.rotulo, selection == t ? RM.Palette.agoraSobre : RM.Palette.textoSecundario)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 14).frame(minHeight: 31)
                        .background(selection == t ? RM.Palette.agora : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == t ? [.isSelected, .isButton] : .isButton)
                .accessibilityIdentifier("progress-tab-" + t.rawValue)
            }
        }
        .padding(4)
        .background(RM.Palette.fundoElevado, in: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// `728:99` "Plano atual": the period. The current plan is the only period the record covers (K35), so it is the only choice.
struct ProgressPeriodMenu: View {
    var body: some View {
        Menu {
            Button(L.t("progress.period.plan")) { }
        } label: {
            HStack(spacing: 6) {
                Text(L.t("progress.period.plan")).rmText(.rotulo).lineLimit(1).fixedSize()
                RMIconView(.chevronBaixo, size: 12).foregroundStyle(RM.Palette.textoSecundario)
            }
            .foregroundStyle(RM.Palette.textoPrimario)
            .padding(.horizontal, 14).frame(minHeight: 39)
            .background(RM.Palette.fundoElevado, in: Capsule())
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityIdentifier("progress-period")
    }
}
