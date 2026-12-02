import CoachingPresentation
import SwiftUI

/// Plano (Figma page 30; reference `509:115` "Semana · semana 3, hoje"). Weeks from `allWeeks()`, phases and planned volume from `weekPlan`
/// (GAP-07), done from `loggedEntries`. "Toque e segure" opens "não posso neste dia" (GAP-09): the engine proposes, the athlete confirms.
/// Under a clinical hold every segment is "Treino pausado por segurança" (`598:2705`): no week, no month, no phases, only the way back.
struct PlanScreen: View {
    enum Segment: String, CaseIterable { case week, month, phases }
    @Environment(AppModel.self) private var model
    @State private var segment: Segment
    @State private var weekIndex: Int?
    var openSession: (PlannedSession) -> Void
    var cantThisDay: (PlannedSession) -> Void
    var openReadiness: () -> Void

    /// `segment`: the segment shown first (Semana; the Debug `-route plan/…` of #98 may open another). `openReadiness`: the readiness
    /// declaration, the only way back from a hold (required: a hold screen never has a silent button).
    init(segment: Segment = .week, openSession: @escaping (PlannedSession) -> Void, cantThisDay: @escaping (PlannedSession) -> Void,
         openReadiness: @escaping () -> Void) {
        _segment = State(initialValue: segment); self.openSession = openSession; self.cantThisDay = cantThisDay; self.openReadiness = openReadiness
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // `509:130`: title and segments on one line; at large text sizes (no Figma frame for Plano) the segments go under the
                // title instead of truncating.
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(L.t("plan.title")).rmText(.numeroL).accessibilityAddTraits(.isHeader).fixedSize()
                        Spacer(minLength: 12)
                        SegmentPicker(selection: $segment)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text(L.t("plan.title")).rmText(.numeroL).accessibilityAddTraits(.isHeader)
                        SegmentPicker(selection: $segment)
                    }
                }
                .padding(.top, 8)
                // Under a clinical hold every segment is "Treino pausado por segurança" (`598:2705`): no plan volume anywhere (#131 P2-5).
                if model.planUnverified {
                    // QRE #183 P1: no plan read, so a hold cannot be ruled out; no week, volume or prescription is shown.
                    StateBanner(tone: .safety, icon: .cadeado, title: L.t("state.opError.title"), message: L.t("reason.RECORD_UNAVAILABLE"))
                        .padding(.top, 20).accessibilityIdentifier("plan-unverified")
                } else if let plan = model.plan, plan.hold != nil {
                    PlanPausedView(plan: plan, guidance: plan.clinicalGuidance, openReadiness: openReadiness)
                } else {
                    switch segment {
                    case .week:
                        PlanWeekView(weekIndex: $weekIndex, openSession: openSession, cantThisDay: cantThisDay)
                    case .month:
                        PlanMonthView(weeks: allWeeks, today: model.plan?.today ?? "", logged: model.logged, weekPlan: model.weekPlan?.weeks ?? [],
                                      currentIndex: model.plan?.weekIndex, paused: model.unplannedRunGate != nil, gated: model.globalGate != nil).padding(.top, 20)
                    case .phases:
                        PlanPhasesTab(model: PlanPhasesModel(weeks: allWeeks, weekPlan: model.weekPlan?.weeks ?? [], logged: model.logged,
                                                             today: model.plan?.today ?? "", currentIndex: model.plan?.weekIndex, totalWeeks: model.plan?.weeks),
                                      current: model.plan?.weekIndex ?? 0, logged: model.logged, weeks: allWeeks)
                    }
                }
            }
            .padding(.horizontal, RM.Space.gutter)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) { RMGlow(color: RM.Palette.luzNeutra) }
        // #176: the screen's light runs up to the top (Figma `509:115`, the glow behind the status bar) and scrolled content never shows
        // through the status bar: the same shade as Hoje, the app background with the glow continued in it, never a dark band.
        .overlay(alignment: .top) { StatusBarShade(glow: RM.Palette.luzNeutra) }
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("screen-plan")
    }

    private var allWeeks: [Week] { model.allWeeksWithCurrent }
}

extension AppModel {
    /// Every week of the plan, the current one as the plan view gives it (fresher than `allWeeks()`).
    var allWeeksWithCurrent: [Week] {
        var w = weeks
        if let cw = plan?.week, let i = w.firstIndex(where: { $0.index == cw.index }) { w[i] = cw }
        return w
    }
}

struct SegmentPicker: View {
    @Binding var selection: PlanScreen.Segment
    var body: some View {
        HStack(spacing: 2) {
            ForEach(PlanScreen.Segment.allCases, id: \.self) { s in
                Button { selection = s } label: {
                    Text(L.t("plan.segment." + s.rawValue)).rmText(.rotulo, selection == s ? RM.Palette.agoraSobre : RM.Palette.textoSecundario)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 14).frame(minHeight: 31)
                        .background(selection == s ? RM.Palette.agora : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == s ? [.isSelected, .isButton] : .isButton)
                .accessibilityIdentifier("plan-segment-" + s.rawValue)
                .accessibilityShowsLargeContentViewer { Text(L.t("plan.segment." + s.rawValue)) }
            }
        }
        .padding(4)
        .background(RM.Palette.fundoElevado, in: Capsule())
        // A compact control, as the system's segmented control and the tab bar: it grows up to the largest standard size and, past it,
        // shows the large content viewer on touch and hold, so three segments always fit a 353 pt row.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// The round 36 pt arrow of the week and month headers (`509:138`).
struct RoundNavButton: View {
    let icon: RMIcon
    let label: String
    let enabled: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            RMIconView(icon, size: 16).foregroundStyle(enabled ? RM.Palette.textoPrimario : RM.Palette.textoTerciario)
                .frame(width: 36, height: 36).background(RM.Palette.fundoElevado, in: Circle())
        }
        .buttonStyle(PressableStyle()).disabled(!enabled).accessibilityLabel(label)
    }
}

