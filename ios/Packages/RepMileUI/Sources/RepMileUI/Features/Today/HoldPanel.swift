import CoachingPresentation
import SwiftUI

/// Hoje under a clinical hold (#99; Figma 72 `805:410` professional assessment, `805:492` urgent care; no Hoje frame exists for these states,
/// so the content frames are the reference, per the orchestrator's method of 27/11). The headline (`805:449` / `805:516`) is
/// `TodayContent`'s; this panel holds the card (`805:451` / `805:518`), "Enquanto isso" with the sports the engine holds (`805:455`,
/// `805:456`), the note (`805:486`) and the actions (`805:575` / `805:581`): "Entendi" the primary (`805:576`), "Declarar que estou
/// pronto" a neutral secondary (`805:578`, fundo/elevado-2, 52 pt). The readiness declaration stays the only way out of the hold and is
/// always offered; nothing here starts, answers or writes anything.
///
/// "Entendi" acknowledges the instruction for this hold (in memory, per hold key): its button goes, the card, the headline and the
/// declaration stay. It never hides the urgent level. (In the Figma it closes the pushed "Não estou 100%" screen; Hoje has nothing to
/// close: this meaning is an open decision reported in #99.)
struct HoldPanel: View {
    let plan: PlanView
    let guidance: ClinicalGuidance
    var declareReady: () -> Void
    @State private var acknowledgement: HoldAcknowledgementState

    init(plan: PlanView, guidance: ClinicalGuidance, declareReady: @escaping () -> Void) {
        self.plan = plan; self.guidance = guidance; self.declareReady = declareReady
        _acknowledgement = State(initialValue: HoldAcknowledgementState(key: UrgentCareBanner.key(for: plan)))
    }

    private var key: String { UrgentCareBanner.key(for: plan) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch guidance {
            case .urgentCare:
                UrgentCareBanner(reportKept: true, underHeadline: true, announceKey: key)
            case .professionalAssessment:
                SafetyCard(title: L.t("hold.professional.title.interim"), message: L.t("hold.professional.body.interim"))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("guidance-professional")
            }
            let sports = Self.heldSports(plan)
            if !sports.isEmpty {
                Text(L.t("hold.meanwhile")).rmText(.micro, RM.Palette.textoTerciario).padding(.top, 22)
                VStack(spacing: 0) {
                    ForEach(Array(sports.enumerated()), id: \.element) { i, sport in
                        if i > 0 { RMDivider() }
                        heldRow(sport)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 2)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.top, 10)
            }
            Text(L.t("hold.note")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            if Self.showsHowBack(plan) { howBack.padding(.top, 16) }
            VStack(spacing: 10) {
                if !acknowledgement.acknowledged {
                    RMButton(L.t("hold.understood"), kind: .now) { acknowledgement.acknowledge() }
                    .accessibilityIdentifier("hold-understood")
                }
                RMButton(L.t("hold.declare"), kind: .neutral, action: declareReady)
                    .accessibilityIdentifier("hold-declare")
            }
            .padding(.top, 20)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("banner-blocked")
        // A new hold (another key) while the panel stays on screen asks again (QRE P3).
        .onChange(of: key) { _, newKey in acknowledgement.show(newKey) }
    }

    /// "Como voltar" (`805:410` / `805:492`, #163 I14): shown only when the engine names the readiness declaration as the hold's exit.
    private var howBack: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L.t("hold.howBack.title")).rmText(.subtitulo)
            Text(L.t("hold.howBack.body")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("hold-how-back")
    }

    /// The engine's exit of the hold is the readiness declaration (sport by sport, `ReadinessViewModel`). Any other exit, or none: no card.
    static func showsHowBack(_ plan: PlanView) -> Bool { plan.hold?.exit.raw == "READINESS_DECLARATION" }

    private func heldRow(_ sport: Sport) -> some View {
        HStack(spacing: 12) {
            RMIconView(sport.icon, size: 18).foregroundStyle(RM.Palette.textoSecundario)
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("hold.sport." + sport.rawValue)).rmText(.subtitulo)
                Text(L.t("hold.sport.detail")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RMIconView(.cadeado, size: 16).foregroundStyle(RM.Palette.textoTerciario)
        }
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("held-sport-" + sport.rawValue)
    }

    /// The copy of the #99 layout (headline, signal, cards, sports, note, actions). Where any of it is pending translation in the running
    /// locale, Hoje keeps the #73 rendering, whose keys are translated (QRE P1: an urgent instruction is never shown in another language).
    static let copyKeys = ["today.hero.urgent.interim", "today.hero.held", "today.signal", "hold.urgent.label.interim", "hold.urgent.title.interim",
                           "hold.urgent.body.interim", "hold.professional.title.interim", "hold.professional.body.interim", "hold.meanwhile",
                           "hold.sport.RUN", "hold.sport.STRENGTH", "hold.sport.detail", "hold.note", "hold.understood", "hold.declare",
                           "hold.howBack.title", "hold.howBack.body"]
    static func layoutAvailable(in localization: String = L.localization) -> Bool { L.translated(copyKeys, in: localization) }

    /// The sports the engine holds (`view.sports[*].state` BLOCKED or HELD), run first. Only what the view says: a sport it does not name
    /// is not listed, and none is listed when the view names none (the card and the headline still say that nothing is prescribed).
    static func heldSports(_ plan: PlanView) -> [Sport] {
        [Sport.run, .strength].filter { ["BLOCKED", "HELD"].contains(plan.sports[$0.rawValue]?.state.raw ?? "") }
    }
}
