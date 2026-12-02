import SwiftUI

/// "Não estou 100%" when the engine held the declaration (HOLD: nothing recorded, #160) — canonical `1791:7728` "Relato NÃO guardado" before
/// the plan starts (#175 A). Never "Falta uma resposta sua" (`598:2601`) and never "Anotado" (`1791:7700`, only when the host really kept the
/// report; the engine keeps none before week 1 today). The "nenhum sinal de alerta" sentence and the "Na <dia>" card only when every asked
/// sign was answered "não": with a sign marked, the route of `805:492` before week 1 depends on #161 (engine) and no text stands in for it.
struct NotFeelingNotSaved: View {
    /// The plan's first day (nil once the plan has started: then only the honest line).
    let startsOn: String?
    let today: String?
    let noSign: Bool
    let sending: Bool
    let retry: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let start = startsOn, let today {
                Text(L.f("nf.notSaved.eyebrow", Fmt.weekdayAndDate(today))).rmText(.micro, RM.Palette.textoTerciario)
                Text(PlanStart.sentence(start: start, today: today)).rmText(.manchete).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(L.t(noSign && startsOn != nil ? "nf.notSaved.body.noSign" : "nf.notSaved.body")).rmText(.corpo, RM.Palette.textoSecundario)
                .fixedSize(horizontal: false, vertical: true)
            if noSign, let start = startsOn {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Fmt.onWeekday(start).capitalizedFirst).rmText(.subtitulo)
                    Text(L.t("nf.notSaved.card.interim")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            VStack(spacing: 10) {
                PlainPrimaryButton(title: L.t("nf.notSaved.retry"), enabled: !sending) { retry() }.accessibilityIdentifier("nf-not-saved-retry")
                SecondaryPillButton(L.t("hold.understood")) { close() }.accessibilityIdentifier("nf-not-saved-close")
            }
            .padding(.top, 12)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("nf-held")
    }
}
