import CoachingPresentation
import SwiftUI

/// The centre "+" of the tab bar (Figma `543:1296`): start an unplanned run now, or log a workout already done.
struct AddWorkoutSheet: View {
    @Environment(\.dismiss) private var dismiss
    var startRun: () -> Void
    var logStrength: () -> Void
    /// A persistent host gate (hold, outside V1 scope, clinical, screen required): no live run starts (fail closed, pending a Product/SSCTR
    /// ruling on unplanned runs under a gate).
    var runBlockedReason: String?
    /// A read is in flight: the gate is not known yet, so the run waits (fail closed) without claiming a reason.
    var runPending = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L.t("add.title")).rmText(.titulo)
            PrimaryActionButton(L.t("add.runNow"), icon: .corrida, fill: RM.Palette.acaoCorrida, textColor: RM.Palette.acaoCorridaTexto, enabled: runBlockedReason == nil && !runPending) { dismiss(); startRun() }
                .accessibilityIdentifier("add-run-now")
            if let r = runBlockedReason { Text(L.f("add.runNow.blocked", r)).rmText(.detalhe, RM.Palette.textoSecundario).accessibilityIdentifier("add-run-blocked") }
            SecondaryPillButton(L.t("add.logDone") + " · " + L.t("add.logStrength"), icon: .forca) { dismiss(); logStrength() }
                .accessibilityIdentifier("add-log-strength")
            Spacer()
        }
        .padding(RM.Space.gutter)
        .presentationDetents([.height(260)])
        .presentationBackground(RM.Palette.fundoElevado)
        .accessibilityElement(children: .contain).accessibilityIdentifier("sheet-add")
    }
}

/// "Adaptações / Algo mudou? · entrada" (Figma 72 `805:2`): the date, "Algo mudou?", and the entries that have a flow in this version. Each
/// opens its own flow; nothing changes on its own. Under a clinical hold the only way on is the readiness declaration. The entries "Dor ou
/// lesão", "Não posso treinar num dia", "Mudar meus dias de treino" and "Vou parar por um tempo" wait for their flows (Founder Decision, #102
/// SPEC): no row leads to a screen that does not exist.
struct ChangesSheet: View {
    @Environment(\.dismiss) private var dismiss
    var notFeeling100: () -> Void
    var readiness: () -> Void
    let blocked: Bool
    /// The plan-local today, for the header ("Qui, 12 nov"); nil while no plan gives the day.
    var today: String?
    /// #175 A (`1791:7601`): the plan's first day while it has not started; the opening line then says when it starts.
    var startsOn: String?
    /// QRE #187 P2-A: "Não estou 100%" is offered only where it may open (`PlanStart.changesOpen`).
    var notFeelingOpen = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Button { dismiss() } label: {
                        RMIconView(.fechar, size: 16).foregroundStyle(RM.Palette.textoPrimario)
                            .frame(width: 36, height: 36).background(RM.Palette.fundoElevado, in: Circle())
                    }
                    .buttonStyle(PressableStyle()).accessibilityLabel(L.t("common.close"))
                    Spacer()
                    if let today { Text(Fmt.weekdayAndDate(today)).rmText(.subtitulo) }
                    Spacer()
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.top, 16)
                Text(L.t("changes.title")).rmText(.manchete).padding(.top, 24).accessibilityAddTraits(.isHeader)
                Text(startsOn.map { L.f("changes.body.beforeStart", PlanStart.day($0)) } ?? L.t("changes.body")).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                VStack(spacing: 0) {
                    if blocked {
                        entry(.check, L.t("readiness.title"), L.t("readiness.note.interim"), id: "changes-readiness") { dismiss(); readiness() }
                    } else if notFeelingOpen {
                        entry(.descanso, L.t("changes.notFeeling"), L.t("changes.notFeeling.detail"), id: "changes-not-feeling") { dismiss(); notFeeling100() }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 2)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.top, 18)
                Text(L.t("changes.footnote")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            }
            .padding(.horizontal, RM.Space.gutter)
            .padding(.bottom, 34)
        }
        .scrollIndicators(.hidden)
        .presentationDetents([.large])
        .presentationBackground(RM.Palette.fundoApp)
        .accessibilityElement(children: .contain).accessibilityIdentifier("sheet-changes")
    }

    private func entry(_ icon: RMIcon, _ title: String, _ detail: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RMIconView(icon, size: 18).foregroundStyle(RM.Palette.textoPrimario)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).rmText(.subtitulo)
                    Text(detail).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                RMIconView(.chevronDireita, size: 16).foregroundStyle(RM.Palette.textoSecundario)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(id)
    }
}
