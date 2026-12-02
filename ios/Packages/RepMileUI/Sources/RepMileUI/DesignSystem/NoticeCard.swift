import SwiftUI

/// Figma "Aviso" (pages 30 and 31: `592:480` "Semana provisória", `645:807` "Não feito", `645:1407` "Provisória", `593:1729` "Proposta
/// recusada"): an icon, a micro label, a title and a detail, on `fundo/elevado` with a 20 pt radius and 16 pt padding.
struct NoticeCard: View {
    let icon: RMIcon
    var iconColor: Color = RM.Palette.textoSecundario
    let label: String?
    let title: String
    let detail: String?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RMIconView(icon, size: 18).foregroundStyle(iconColor).padding(.top, label == nil ? 2 : 0)
            VStack(alignment: .leading, spacing: 4) {
                if let label { Text(label).rmText(.micro, RM.Palette.textoTerciario) }
                Text(title).rmText(.subtitulo).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// Figma "Etiqueta" (`519:1139`, `509:293`): a small capsule label next to a title. `strong` is the "luz do agora" variant ("Próxima").
struct TagLabel: View {
    let text: String
    var strong = false
    var tint: Color? = nil
    var body: some View {
        Text(text).rmText(.rotulo, strong ? RM.Palette.agoraSobre : (tint ?? RM.Palette.textoSecundario))
            .padding(.horizontal, strong ? 10 : 9).padding(.vertical, strong ? 4 : 3)
            .background(strong ? RM.Palette.agora : RM.Palette.fundoElevado2, in: Capsule())
    }
}

/// Figma "Voltar para esta semana" / "Voltar para novembro" (`592:480`, `596:1812`): a small pill that returns to the current period.
struct ReturnPill: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                RMIconView(.hoje, size: 14)
                Text(title).rmText(.rotulo)
            }
            .foregroundStyle(RM.Palette.textoPrimario)
            .padding(.horizontal, 12).frame(minHeight: 30)
            .background(RM.Palette.fundoElevado, in: Capsule())
        }
        .buttonStyle(PressableStyle())
    }
}

/// Figma "Botão · Continuar" / "Seguir com o plano" (`843:2200`, 72 `805:354`): 52 pt, full width, `agora`, text only. Disabled renders
/// the neutral locked variant.
struct PlainPrimaryButton: View {
    let title: String
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).rmText(.botao, enabled ? RM.Palette.agoraSobre : RM.Palette.textoTerciario)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(enabled ? RM.Palette.agora : RM.Palette.fundoElevado2, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
    }
}
