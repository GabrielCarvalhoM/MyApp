import CoachingPresentation
import SwiftUI

/// "Sugestão · aguarda você" (Figma 20 `575:1713`, #163 I12): before and after (`575:1717`), "Aceitar mudança" (`575:1738`) and "Manter
/// como está" (`575:1744`). "O que houve / muda / fica" and "Ver outras opções" have no engine source and are not shown; the time of day of
/// the Figma's rows is not shown (#147). State and the two writes live in `PendingChangeViewModel`; this view renders.
struct PendingChangeCard: View {
    @State private var viewModel: PendingChangeViewModel
    let changes: [PendingChangeViewModel.Change]
    let today: String

    init(viewModel: PendingChangeViewModel, changes: [PendingChangeViewModel.Change], today: String) {
        _viewModel = State(initialValue: viewModel); self.changes = changes; self.today = today
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L.t("today.change.header")).rmText(.micro, RM.Palette.textoTerciario)
            if changes.isEmpty {
                Text(L.t("move.proposal.unavailable")).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("today-change-unavailable")
            }
            ForEach(changes) { c in row(c) }
            if case .failed(let code) = viewModel.phase {
                Text(L.t(PendingChangeViewModel.failureKey(code))).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("today-change-failed")
            }
            if case .done(.accept) = viewModel.phase {
                Text(L.t("move.accepted")).rmText(.subtitulo).accessibilityIdentifier("today-change-accepted")
            }
            PrimaryActionButton(L.t("today.change.accept"), icon: .check, enabled: viewModel.canAccept(changes)) { Task { await viewModel.accept(changes) } }
                .accessibilityIdentifier("today-change-accept")
            SecondaryPillButton(L.t("today.change.keep")) { Task { await viewModel.keep() } }
                .disabled(!viewModel.canKeep)
                .accessibilityIdentifier("today-change-keep")
        }
        .padding(20)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("today-change")
    }

    private func row(_ c: PendingChangeViewModel.Change) -> some View {
        HStack(spacing: 8) {
            side(L.t("today.change.before"), c.before, highlighted: false)
            RMIconView(.chevronDireita, size: 16).foregroundStyle(RM.Palette.textoTerciario).accessibilityHidden(true)
            side(L.t("today.change.after"), c.after, highlighted: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func side(_ label: String, _ s: PendingChangeViewModel.Change.Side?, highlighted: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            Text(label).rmText(.micro, RM.Palette.textoTerciario)
            Text(s?.title ?? L.t("today.change.free")).rmText(.subtitulo).lineLimit(1).minimumScaleFactor(0.8)
            if let s {
                let day = s.date == today ? L.t("today.change.today") : Fmt.weekdayName(s.date)
                Text([s.minutes.map { L.f("common.minutes", Fmt.minutes($0)) }, day].compactMap { $0 }.joined(separator: " · "))
                    .rmText(.detalhe, RM.Palette.textoSecundario).lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RM.Palette.fundoElevado2, in: shape)
        .overlay(shape.strokeBorder(highlighted ? RM.Palette.agora : .clear, lineWidth: 1.5))
    }
}
