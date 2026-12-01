import SwiftUI

/// What the load error on Hoje (`577:2074` "Hoje / Sistema · erro ao carregar") shows. Pure, so the mapping is unit-tested: the stale-version
/// code keeps its own explanation; "Ver o plano salvo neste aparelho" only when the record still reads weeks to show; the last update only
/// when this run read the record in full before.
struct LoadErrorContent: Equatable {
    let body: String
    let lastUpdate: String?
    let offersSavedPlan: Bool

    static func of(code: String, hasSavedPlan: Bool, lastReadAt: Date?, timeZone: TimeZone = .current) -> LoadErrorContent {
        LoadErrorContent(body: code == "CONFLICT_STALE_VERSION" ? L.t("state.stale.body") : L.t("loadError.body"),
                         lastUpdate: lastReadAt.map { L.f("loadError.lastUpdate", Fmt.weekdayAndTime($0, in: timeZone)) },
                         offersSavedPlan: hasSavedPlan)
    }
}

/// Hoje when the record could not be read (`577:2074`): the tab bar stays (the shell places it), "Tentar de novo" reads again and "Ver o
/// plano salvo neste aparelho" opens Plano when there is one. No start here: without a plan read nothing may start (`unplannedRunGate`).
struct LoadErrorView: View {
    let code: String
    var retry: () -> Void
    var openSavedPlan: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let c = LoadErrorContent.of(code: code, hasSavedPlan: model.hasSavedPlan, lastReadAt: model.lastReadAt)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {   // `577:2089` "Data e perfil": the device's day (no plan day was read); the avatar is still loading
                    Text(Fmt.longDay(Fmt.deviceDay(Date()))).rmText(.micro, RM.Palette.textoSecundario)
                    Spacer()
                    Circle().fill(RM.Palette.fundoElevado2).frame(width: 36, height: 36).accessibilityHidden(true)
                }
                .padding(.top, 6).padding(.horizontal, RM.Space.gutter)
                VStack(alignment: .leading, spacing: 12) {   // `577:2092`
                    (Text(L.t("loadError.lead") + " ").foregroundStyle(RM.Palette.textoTerciario) + Text(L.t("loadError.rest")))
                        .rmText(.manchete).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(c.body).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 16).padding(.horizontal, RM.Space.gutter)
                panels(c).padding(.top, 22)
                VStack(spacing: 10) {   // `577:2115`
                    PrimaryActionButton(L.t("common.tryAgain"), icon: .repetir, action: retry).accessibilityIdentifier("state-retry")
                    if c.offersSavedPlan {
                        Button(action: openSavedPlan) {
                            HStack(spacing: 10) {
                                RMIconView(.lista, size: 18)
                                Text(L.t("loadError.savedPlan")).rmText(.botao).multilineTextAlignment(.center)
                            }
                            .foregroundStyle(RM.Palette.textoPrimario)
                            .padding(.horizontal, 16)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(RM.Palette.fundoElevado2, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityIdentifier("state-saved-plan")
                    }
                }
                .padding(.top, 26).padding(.horizontal, RM.Space.gutter)
            }
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) { RMGlow(color: RM.Palette.luzNeutra) }
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("state-operational-error")
    }

    /// `577:2095` "Semana em painéis": the week's panels with nothing in them, the focused one saying there is no data now.
    private func panels(_ c: LoadErrorContent) -> some View {
        GeometryReader { geo in
            let mid = geo.size.width / 2, focus: CGFloat = max(40, min(190, geo.size.width - 120))   // never negative (first layout pass)
            ZStack(alignment: .topLeading) {
                ForEach([-3, -2, -1, 1, 2, 3], id: \.self) { i in
                    let x = i < 0 ? mid - focus / 2 - 4 - CGFloat(-i) * 44 : mid + focus / 2 + 4 + CGFloat(i - 1) * 44
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(RM.Palette.fundoElevado).frame(width: 40, height: 306).offset(x: x)
                }
                RoundedRectangle(cornerRadius: 20, style: .continuous).fill(RM.Palette.fundoElevado2).frame(width: focus, height: 306).offset(x: mid - focus / 2)
                Rectangle().fill(RM.Palette.linhaBase).frame(height: 1).offset(y: 170)
                VStack(spacing: 8) {
                    RMIconView(.repetir, size: 20).foregroundStyle(RM.Palette.textoPrimario)
                        .frame(width: 48, height: 48).background(RM.Palette.fundoTrilho, in: Circle())
                    Text(L.t("loadError.noData")).rmText(.titulo).multilineTextAlignment(.center)
                    if let u = c.lastUpdate {
                        Text(u).rmText(.detalhe, RM.Palette.textoSecundario).multilineTextAlignment(.center).accessibilityIdentifier("state-last-update")
                    }
                }
                .frame(width: focus - 16, height: 256).offset(x: mid - focus / 2 + 8, y: 42)
            }
            .accessibilityElement(children: .combine)
        }
        .frame(height: 340)
        .clipped()
    }
}
