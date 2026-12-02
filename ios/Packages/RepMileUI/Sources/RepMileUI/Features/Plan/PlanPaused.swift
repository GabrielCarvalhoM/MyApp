import CoachingPresentation
import SwiftUI

/// "Plano / Sistema · treino pausado por segurança" (Figma 30 `598:2705`). A clinical hold: no week, no dose; the empty double-lane track
/// with "Sem prescrição", the hold's message at the engine's own guidance level (#73: URGENT_CARE_ADVISED is shown as such, never lowered),
/// and "Como voltar": one card per sport the engine holds (#99 `HoldPanel.heldSports`: BLOCKED or HELD, never inferred), each opening the
/// readiness declaration (nothing pre-answered there). The hold's instant is shown in the device's time, as Hoje shows it (#99).
struct PlanPausedView: View {
    let plan: PlanView
    let guidance: ClinicalGuidance?
    let openReadiness: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// The way back under "Como voltar": one card per sport the engine holds, or (when the view names none) the single declaration Hoje
    /// offers. Never no way back (QRE #131 P3-2).
    enum WayBack: Equatable {
        case perSport([Sport])
        case single
        static func of(_ plan: PlanView) -> WayBack {
            let held = HoldPanel.heldSports(plan)
            return held.isEmpty ? .single : .perSport(held)
        }
    }
    private var held: [Sport] { if case .perSport(let s) = WayBack.of(plan) { return s }; return [] }
    private var announceKey: String { UrgentCareBanner.key(for: plan) }

    /// "Você informou um sinal de alerta hoje, às 8h10." when the hold began today on this device; otherwise the sentence without the time.
    private var message: String {
        guard let since = plan.hold?.since, let time = Fmt.timeToday(since) else { return L.t("plan.paused.body.interim") }
        return L.f("plan.paused.body.today.interim", time)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // `598:2705`: the caption inside the empty track; at accessibility sizes it goes under the track, whole (§6).
            let caption = VStack(spacing: 2) {
                Text(L.t("plan.paused.ring")).rmText(.rotulo)
                if held.count == 2 { Text(L.t("plan.paused.ring.both")).rmText(.detalhe, RM.Palette.textoSecundario) }
            }
            .multilineTextAlignment(.center)
            VStack(spacing: 12) {
                ZStack {
                    Capsule().stroke(RM.Palette.fundoTrilho, lineWidth: 16).frame(width: 190, height: 130)
                    Capsule().stroke(RM.Palette.fundoElevado2, lineWidth: 14).frame(width: 150, height: 90)
                    if !typeSize.isAccessibilitySize { caption.lineLimit(1).minimumScaleFactor(0.5).frame(width: 120, height: 58) }
                }
                if typeSize.isAccessibilitySize { caption.fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 56)
            .accessibilityElement(children: .combine)
            if guidance == .urgentCare {
                UrgentCareBanner(reportKept: true, announceKey: announceKey).padding(.top, 28).accessibilityIdentifier("plan-paused-urgent")
            } else {
                VStack(spacing: 8) {
                    Text(L.t("state.blocked.title")).rmText(.titulo).accessibilityAddTraits(.isHeader)
                    Text(message).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, 28)
                .accessibilityElement(children: .combine)
            }
            Text(L.t("plan.paused.how")).rmText(.micro, RM.Palette.textoTerciario).padding(.top, 28)
            Text(L.t("plan.paused.oneAtATime")).rmText(.subtitulo).padding(.top, 8)
            VStack(spacing: 12) {
                if WayBack.of(plan) == .single {
                    // The engine names no held sport: still the one way back, as Hoje's hold panel offers it (QRE #131 P3-2).
                    RMButton(L.t("hold.declare"), kind: .neutral, action: openReadiness).accessibilityIdentifier("plan-paused-declare")
                }
                ForEach(held, id: \.self) { sport in
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 8) {
                            RMIconView(sport.icon, size: 16).foregroundStyle(RM.Palette.textoSecundario)
                            Text(L.t("plan.paused.held." + sport.rawValue)).rmText(.subtitulo, RM.Palette.textoSecundario)
                        }
                        // Both declarations the same: 16 pt inside, wrapping at large text sizes instead of truncating.
                        Button(action: openReadiness) {
                            Text(L.t("plan.paused.declare." + sport.rawValue)).rmText(.rotulo)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .frame(maxWidth: .infinity, minHeight: 46)
                                .background(RM.Palette.fundoElevado2, in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("plan-paused-declare-\(sport.rawValue)")
                    }
                    .padding(16)
                    .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
            .padding(.top, 12)
            Text(L.t("plan.paused.footnote")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true).padding(.top, 12)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plan-paused")
    }
}
