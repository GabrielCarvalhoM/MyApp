import SwiftUI

/// 32 "Seu plano fica neste iPhone" (`837:1323`, sheet `1791:10754`; Founder #174 option A): V1 has no account backend (#28), so the sheet
/// says where the plan lives and offers the one way on that works, "Continuar neste iPhone". No account button, no "Já tenho conta", no
/// "Em breve": login, sync/backup and subscription stay tracked in #28 for when a backend exists. The text is true of the composed app: the
/// record, the run recordings and the onboarding draft live in Application Support (excluded from the device backup) and go with the app;
/// the Keychain keeps only the record's integrity key and anchor (`ThisDeviceOnly`, no plan or log), which the next install's first launch
/// removes (CoachingHost `FirstLaunch`). Sized to its content and scrolling at large text, so the legal line is never cut.
struct OnboardingLocalPlanSheet: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let continueHere: () -> Void
    /// The content's height: the sheet is as tall as what it says (visual #188 P3), never a fixed guess that leaves a gap.
    @State private var contentHeight: CGFloat = 330
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L.t("ob.local.title")).rmText(.titulo).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(L.t("ob.local.body")).rmText(.corpo, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                }
                OBPrimaryButton(title: L.t("ob.local.continue"), height: 56, id: "ob-continue-here", action: continueHere)
                // No terms or privacy document exists yet: the two names are said as the Figma draws them, without a link.
                Text(L.t("ob.local.terms")).rmText(.detalhe, RM.Palette.textoTerciario).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, RM.Space.gutter).padding(.top, 24).padding(.bottom, 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(contentHeight + 12), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(RM.Palette.fundoElevado)
        .accessibilityElement(children: .contain).accessibilityIdentifier("ob-account")
    }
}

/// 33 "Assinar · build de teste" (`1491:8865`, D18 assinatura A): the test badge, no price ("a definir"), no offer, no trial, nothing
/// bought. The canonical paywall (`851:9600`) is for the commercial build with a real App Store offer.
struct OnboardingTestSubscriptionView: View {
    let preview: OnboardingPlanPreview
    let race: RaceDistance?
    let done: () -> Void
    @State private var annual = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Button(action: done) {
                    RMIconView(.fechar, size: 16).foregroundStyle(RM.Palette.textoPrimario)
                        .frame(width: 36, height: 36).background(RM.Palette.fundoElevado, in: Circle()).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel(L.t("ob.close")).accessibilityIdentifier("ob-test-close")
                Spacer()
                Text(L.t("ob.test.title")).rmText(.subtitulo).accessibilityAddTraits(.isHeader)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("ob.test.badge")).rmText(.micro, RM.Palette.marco)
                        .padding(.horizontal, 10).padding(.vertical, 5).background(RM.Palette.marcoSuave, in: Capsule())
                    Text(L.t("ob.test.ready")).rmText(.micro, RM.Palette.textoTerciario)
                    if let race, [.fiveK, .tenK].contains(race), let weeks = preview.raceWeeks {
                        Text(L.f("ob.goalDone.title", "\(weeks)", OBText.race(race))).rmText(.manchete).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, RM.Space.gutter).padding(.top, 14)
                OBWeekArt(run: preview.runDays, strength: preview.strengthDays, longRun: preview.longRunDay).padding(.top, 12)
                if let raceDay = preview.raceDay, let counts = preview.weekCounts {
                    Text(L.f("ob.test.week1", counts, OBText.dayMonthLong(raceDay))).rmText(.detalhe, RM.Palette.textoSecundario)
                        .fixedSize(horizontal: false, vertical: true).padding(.horizontal, RM.Space.gutter).padding(.top, 6)
                }
                VStack(spacing: 8) {
                    plan(L.t("ob.test.annual"), on: annual) { annual = true }
                    plan(L.t("ob.test.monthly"), on: !annual) { annual = false }
                }
                .padding(.horizontal, RM.Space.gutter).padding(.top, 12)
            }
            .scrollIndicators(.hidden).obScrollAnchor()
            VStack(alignment: .leading, spacing: 10) {
                OBPrimaryButton(title: L.t("ob.test.continue"), id: "ob-test-continue", action: done)
                Text(L.t("ob.test.note")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true)
                // No terms or privacy document exists yet: the two names are shown as the Figma draws them, without a link.
                HStack(spacing: 20) {
                    Text(L.t("ob.test.terms")); Text(L.t("ob.test.privacy"))
                }
                .font(RMTextStyle.rotulo.font).foregroundStyle(RM.Palette.textoSecundario).frame(maxWidth: .infinity)
            }
            .padding(.horizontal, RM.Space.gutter).padding(.vertical, 8)
        }
        .accessibilityElement(children: .contain).accessibilityIdentifier("ob-test-subscription")
    }

    private func plan(_ name: String, on: Bool, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            HStack(spacing: 12) {
                OBRadio(selected: on)
                Text(name).rmText(.subtitulo, on ? RM.Palette.textoPrimario : RM.Palette.textoSecundario).frame(maxWidth: .infinity, alignment: .leading)
                Text(L.t("ob.test.price")).rmText(.rotulo, RM.Palette.textoTerciario)
            }
            .padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 48)
            .background(on ? RM.Palette.fundoElevado2 : .clear, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(on ? RM.Palette.agora : RM.Palette.linhaDivisor, lineWidth: on ? 2 : 1.5))
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
    }
}
