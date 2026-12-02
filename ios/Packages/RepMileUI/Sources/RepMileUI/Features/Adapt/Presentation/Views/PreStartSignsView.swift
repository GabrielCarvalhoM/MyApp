import SwiftUI

/// SSCTR_PRESTART_NOTICE C1/C3 (02/12), before the plan's first day with the safety gate closed: the engine's five urgent signs asked on the
/// screen itself, with the "Não estou 100%" sign list (`SignQuestionnaire`, Figma `843:1631`: existing copy, `YesNo`, nothing pre-answered),
/// then what the answers reach (`PreStartSigns.Guidance`): one urgent "sim" is `PreStartUrgentNotice` as it is; every line "não" the neutral
/// line. Nothing is sent (C2). TEMPORARY: goes with the pre-start branch of `PlanStart.signsRoute` once #161 is integrated.
struct PreStartSignsBlock: View {
    @Binding var answers: [String: Bool]
    let guidance: PreStartSigns.Guidance
    /// False when the engine already routes the record at urgent care (its own banner says it; never two levels at once, C7).
    var urgentNotice = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SignQuestionnaire(title: L.t("signs.title"), signs: PreStartSigns.urgent, answers: $answers)
            switch guidance {
            case .urgent where urgentNotice: PreStartUrgentNotice()
            case .neutral: PreStartNeutralLine()
            default: EmptyView()
            }
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("prestart-signs")
    }
}

/// Every urgent line "não" (C1): the conditional instruction only, no "Urgente" label, no alert outline, no announcement. Existing copy;
/// shown only where it is translated (QRE #188 P2-a: never a Portuguese line in en/es).
struct PreStartNeutralLine: View {
    static let keys = ["hold.urgent.title.interim", "hold.urgent.body.interim"]
    var body: some View {
        if L.translated(Self.keys) {
            Text(Self.keys.map(L.t).joined(separator: ". ")).rmText(.detalhe, RM.Palette.textoSecundario)
                .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("prestart-neutral")
        }
    }
}
