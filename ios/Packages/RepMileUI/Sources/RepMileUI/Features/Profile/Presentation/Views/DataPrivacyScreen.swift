import CoachingPresentation
import SwiftUI

/// Perfil › Dados e privacidade (`842:1948`). What is kept and why, the consents and the rights the app backs today (#163 B5): erase health
/// reports and erase the account. Export, correct data, the anonymous-use consent and the privacy policy note need what V1 does not have yet
/// and are left out. The writes and the erase confirmation live in `ProfileViewModel`; this view renders them.
struct DataPrivacyScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ProfileViewModel

    init(viewModel: ProfileViewModel) { _viewModel = State(initialValue: viewModel) }

    /// `842:1975` "O que guardamos e para quê": icon and copy key per row.
    private static let kept: [(RMIcon, String)] = [(.historico, "training"), (.plano, "plan"), (.cadeado, "health"), (.relogio, "appleHealth"),
                                                   (.ajustes, "profile")]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {   // `842:1963` "Navegação"
                    Button { dismiss() } label: {
                        RMIconView(.chevronEsquerda, size: 16).foregroundStyle(RM.Palette.textoPrimario)
                            .frame(width: 36, height: 36).background(RM.Palette.fundoElevado, in: Circle())
                    }
                    .buttonStyle(PressableStyle()).accessibilityLabel(L.f("common.backTo", L.t("profile.title"))).accessibilityIdentifier("privacy-back")
                    Spacer()
                    Text(L.t("profile.dataPrivacy")).rmText(.subtitulo)
                    Spacer()
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.top, 4)
                Text(L.t("privacy.title")).rmText(.manchete).padding(.top, 22).accessibilityAddTraits(.isHeader)

                section(L.t("privacy.kept"), radius: 20) {
                    ForEach(Array(Self.kept.enumerated()), id: \.offset) { i, row in
                        if i > 0 { RMDivider() }
                        HStack(spacing: 12) {
                            RMIconView(row.0, size: 18).foregroundStyle(RM.Palette.textoPrimario)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(L.t("privacy.kept." + row.1)).rmText(.subtitulo)
                                Text(L.t("privacy.kept." + row.1 + ".detail")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 12)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 24)

                section(L.t("privacy.consents"), radius: 22) { consents }.padding(.top, 26)
                Text(L.t("privacy.consents.note")).rmText(.detalhe, RM.Palette.textoTerciario).fixedSize(horizontal: false, vertical: true).padding(.top, 10)

                section(L.t("privacy.rights"), radius: 20) {
                    Button { viewModel.confirm = .health } label: {
                        ProfileRow(title: L.t("privacy.eraseHealth"), detail: L.t("privacy.eraseHealth.detail")).padding(.vertical, -1)
                    }
                    .buttonStyle(.plain).disabled(viewModel.isWriting).accessibilityIdentifier("profile-erase-health")
                    RMDivider()
                    Button { viewModel.confirm = .account } label: {
                        ProfileRow(title: L.t("privacy.eraseAccount"), detail: L.t("privacy.eraseAccount.detail"), titleColor: RM.Palette.negativo)
                            .padding(.vertical, -1)
                    }
                    .buttonStyle(.plain).disabled(viewModel.isWriting).accessibilityIdentifier("profile-erase-account")
                }
                .padding(.top, 26)
            }
            .padding(.horizontal, RM.Space.gutter)
            .padding(.bottom, 34)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) { RMGlow(color: RM.Palette.luzNeutra) }
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("screen-data-privacy")
        .onChange(of: viewModel.consentFailed) { old, new in
            // VoiceOver hears a consent write that was not recorded (a failed revocation is a privacy fact), not only sees it.
            if !new.subtracting(old).isEmpty { AccessibilityNotification.Announcement(L.t("profile.consent.failed")).post() }
        }
        .confirmationDialog(viewModel.confirm == .account ? L.t("profile.eraseAccount.confirm") : L.t("profile.eraseHealth.confirm"),
                            isPresented: Binding(get: { viewModel.confirm != nil }, set: { if !$0 { viewModel.confirm = nil } }), titleVisibility: .visible) {
            Button(L.t("profile.erase"), role: .destructive) {
                let which = viewModel.confirm
                Task { await viewModel.erase(which) }
            }
            .disabled(viewModel.isWriting)
            .accessibilityIdentifier("profile-erase-confirm")
        }
    }

    /// `842:2024`: coaching is required (no switch); health signals and learning show the state the engine recorded here, as a switch that
    /// does the one opposite write. A state this screen does not know is never drawn as on or off: one menu offers both writes instead.
    @ViewBuilder private var consents: some View {
        HStack(spacing: 12) {
            consentText(.coaching)
            Text(L.t("privacy.consent.required")).rmText(.rotulo, RM.Palette.textoSecundario)
                .padding(.horizontal, 10).padding(.vertical, 4).background(RM.Palette.fundoElevado2, in: Capsule())
        }
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        ForEach([ConsentPurpose.healthSignals, .learning], id: \.self) { p in
            RMDivider()
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    consentText(p)
                    control(p)
                }
                if viewModel.consentFailed.contains(p) {
                    Text(L.t("profile.consent.failed")).rmText(.detalhe, RM.Palette.negativo).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("consent-failed-\(p.rawValue)")
                }
            }
            .padding(.vertical, 14)
        }
    }

    private func consentText(_ p: ConsentPurpose) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(L.t("profile.consent." + p.rawValue)).rmText(.subtitulo)
            Text(L.t("privacy.consent." + p.rawValue + ".detail")).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func control(_ p: ConsentPurpose) -> some View {
        switch viewModel.consentState(p) {
        case .granted, .revoked:
            let on = viewModel.consentState(p) == .granted
            Button { Task { await viewModel.setConsent(p, granted: !on) } } label: { ConsentSwitch(on: on) }
                .buttonStyle(.plain).disabled(viewModel.isWriting)
                .accessibilityLabel(L.t("profile.consent." + p.rawValue))
                .accessibilityValue(L.t(on ? "privacy.consent.on" : "privacy.consent.off"))
                .accessibilityHint(L.t(on ? "profile.consent.revoke" : "profile.consent.grant"))
                .accessibilityAddTraits(.isToggle)
                .accessibilityIdentifier("consent-switch-\(p.rawValue)")
        case .unknown:
            Menu {
                Button(L.t("profile.consent.grant")) { Task { await viewModel.setConsent(p, granted: true) } }
                Button(L.t("profile.consent.revoke")) { Task { await viewModel.setConsent(p, granted: false) } }
                    .accessibilityIdentifier("consent-revoke-\(p.rawValue)")
            } label: {
                RMIconView(.mais, size: 18).foregroundStyle(RM.Palette.textoPrimario)
                    .frame(width: 44, height: 44).background(RM.Palette.fundoElevado2, in: Circle())
            }
            .disabled(viewModel.isWriting)
            .accessibilityLabel(L.t("profile.consent." + p.rawValue))
            .accessibilityIdentifier("consent-menu-\(p.rawValue)")
        }
    }

    private func section<Content: View>(_ title: String, radius: CGFloat, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).rmText(.micro, RM.Palette.textoTerciario).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 16).padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }
}

/// Figma "Ligado" (`842:2036`, 46 × 28): agora track, agora/sobre knob; off is the track of fundo/trilho with the knob on the left.
struct ConsentSwitch: View {
    let on: Bool
    var body: some View {
        Capsule().fill(on ? RM.Palette.agora : RM.Palette.fundoTrilho)
            .frame(width: 46, height: 28)
            .overlay(alignment: on ? .trailing : .leading) {
                Circle().fill(on ? RM.Palette.agoraSobre : RM.Palette.textoSecundario).frame(width: 22, height: 22).padding(3)
            }
            .frame(minWidth: 46, minHeight: 44)
            .contentShape(Rectangle())
    }
}
