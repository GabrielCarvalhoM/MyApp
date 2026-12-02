import SwiftUI

/// "Não estou 100%" held by the engine before the plan's first day (HOLD: nothing recorded, #160) — canonical `1791:7728` "Relato NÃO
/// guardado" (#175 A). Factual: the plan has not started and the report was not kept; no retry (the engine's HOLD before week 1 is
/// deterministic, QRE #187 P2-1). Never "Falta uma resposta sua" (`598:2601`) and never "Anotado" (`1791:7700`, only when the host really kept
/// the report). The "nenhum sinal de alerta" sentence and the "Na <dia>" card only with no warning at all (every sign "não", the screen in
/// full with no flag, QRE #187 P1-1); the route of `805:492` before week 1 depends on #161 (engine) and no text stands in for it. Reached
/// only behind `PreStartSafetyGate`.
struct NotFeelingNotSaved: View {
    let startsOn: String
    let today: String?
    let noSign: Bool
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let today {
                Text(L.f("nf.notSaved.eyebrow", Fmt.weekdayAndDate(today))).rmText(.micro, RM.Palette.textoTerciario)
                Text(PlanStart.sentence(start: startsOn, today: today)).rmText(.manchete).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            Text(L.t(noSign ? "nf.notSaved.body.noSign" : "nf.notSaved.body")).rmText(.corpo, RM.Palette.textoSecundario)
                .fixedSize(horizontal: false, vertical: true)
            if noSign {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Fmt.onWeekday(startsOn).capitalizedFirst).rmText(.subtitulo)
                    Text(L.t("nf.notSaved.card.interim")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            SecondaryPillButton(L.t("hold.understood")) { close() }.accessibilityIdentifier("nf-not-saved-close").padding(.top, 12)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("nf-held")
    }
}
