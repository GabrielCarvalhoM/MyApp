import SwiftUI

/// The state labels after the sport label of a planned session (Figma 31 `645:807`, `645:1407`, `645:749`).
struct StateChips: ViewModifier {
    let chips: [String]
    func body(content: Content) -> some View {
        HStack(spacing: 8) {
            content
            ForEach(chips, id: \.self) { TagLabel(text: $0) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// "Treino planejado / Estado · sem prescrição por segurança" (Figma 31 `645:749`): a clinical hold, no dose. The lock, the hold's message
/// (INTERIM wording, G04) and the way back for this sport: the readiness declaration, nothing pre-answered there.
struct SessionHeldView: View {
    let sport: Sport
    let onReadiness: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            RMIconView(.cadeado, size: 24).foregroundStyle(RM.Palette.textoPrimario)
                .frame(width: 56, height: 56).background(RM.Palette.fundoElevado, in: Circle())
                .padding(.top, 56)
            Text(L.t("session.held.heading")).rmText(.titulo).multilineTextAlignment(.center).padding(.top, 10).accessibilityAddTraits(.isHeader)
            Text(L.t("session.held.body.interim")).rmText(.corpo, RM.Palette.textoSecundario).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 10).padding(.horizontal, 8)
            Button(action: onReadiness) {
                Text(L.t("plan.paused.declare." + sport.rawValue)).rmText(.botao)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .background(RM.Palette.fundoElevado2, in: Capsule())
            }
            .buttonStyle(PressableStyle())
            .padding(.top, 28)
            .accessibilityIdentifier("session-held-declare")
            Text(L.t("plan.paused.footnote")).rmText(.detalhe, RM.Palette.textoTerciario).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session-held-card")
    }
}

/// Figma copy that promises a capability this version does not have yet, kept behind a switch until its Founder Decision (#102 SPEC).
enum PendingDecisions {
    /// FD-5: `645:807` ends "Se você fez e o registro não chegou, corrija por aqui.", but there is no way to log or correct a past planned
    /// session from here. Off: the card says only "Nada mais muda nesta semana." (QRE #131 P3-1).
    static let correctPastSessionHere = false
}
