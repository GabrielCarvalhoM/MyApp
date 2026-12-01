import CoachingPresentation
import SwiftUI

/// Perfil (`512:985` "Perfil / Visão geral"). Only the rows the app can back today (#163 B5): a row whose screen or data needs a contract
/// not yet available (goals, plan settings, personal data, account, units, notifications, subscription, help, sign out, totals, training
/// focus, care report with the pain route) is left out rather than shown inert; the Figma has no disabled state for them. Its top is the
/// "sem assinatura" variant (`937:2246`): no subscription label.
struct ProfileScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var openZones: () -> Void
    var openDataPrivacy: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {   // `512:1000` "Título": respiro, title, close
                    Color.clear.frame(width: 36, height: 36)
                    Spacer()
                    Text(L.t("profile.title")).rmText(.subtitulo).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { dismiss() } label: {
                        RMIconView(.fechar, size: 16).foregroundStyle(RM.Palette.textoPrimario)
                            .frame(width: 36, height: 36).background(RM.Palette.fundoElevado, in: Circle())
                            .frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .buttonStyle(PressableStyle()).accessibilityLabel(L.t("common.close")).accessibilityIdentifier("profile-close")
                    .frame(width: 36, height: 36)
                }
                .padding(.top, 4)
                VStack(spacing: 6) {   // `512:1007` "Identidade"
                    ProfileAvatar(initials: model.initials, runShare: ProfileAvatar.runShare(model.plan?.week?.sessions ?? []))
                    Text(model.athleteName).rmText(.manchete).multilineTextAlignment(.center).padding(.top, 10)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 20)

                ProfileSection(L.t("profile.section.you")) {   // `520:1194`
                    Button(action: openZones) { ProfileRow(title: L.t("profile.paces")) }
                        .buttonStyle(.plain).accessibilityIdentifier("profile-hr-zones")
                }
                ProfileSection(L.t("profile.section.app")) {   // `520:1217`: the language follows the iPhone's (Settings › RepMile)
                    Button { if let u = URL(string: UIApplication.openSettingsURLString) { openURL(u) } } label: {
                        ProfileRow(title: L.t("profile.language"), value: Self.languageName())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("profile-language")
                }
                ProfileSection(L.t("profile.section.integrations")) {   // `520:1239`
                    Button(action: openDataPrivacy) { ProfileRow(title: L.t("profile.dataPrivacy")) }
                        .buttonStyle(.plain).accessibilityIdentifier("profile-data-privacy")
                }
            }
            .padding(.horizontal, RM.Space.gutter)
            .padding(.bottom, 48)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .top) { RMGlow(color: RM.Palette.luzNeutra) }
        .background(RM.Palette.fundoApp.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityIdentifier("screen-profile")
    }

    /// The app's language as the athlete reads it ("Português", "English", "Español"): the localization in use, named in itself.
    static func languageName(_ localization: String = L.localization) -> String {
        let loc = Locale(identifier: localization)
        return (loc.localizedString(forLanguageCode: localization) ?? localization).capitalized(with: loc)
    }
}

/// `512:1008` "Avatar · anel do foco (corrida 60, força 40)": the ring shows the plan's real division between run and strength (QRE #183
/// P3): the share of the current week's planned minutes; an even split when the plan was not read or plans no minutes of either.
struct ProfileAvatar: View {
    let initials: String
    var runShare: Double = 0.5

    static func runShare(_ sessions: [PlannedSession]) -> Double {
        func minutes(_ sport: String) -> Double {
            sessions.filter { $0.sport.raw == sport }.compactMap { $0.prescription?.durationMinutes }.reduce(0, +)
        }
        let run = minutes("RUN"), strength = minutes("STRENGTH")
        return run > 0 && strength > 0 ? run / (run + strength) : 0.5
    }

    var body: some View {
        ZStack {
            Circle().trim(from: 0, to: runShare).stroke(RM.Palette.corrida, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Circle().trim(from: runShare, to: 1).stroke(RM.Palette.forca, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
            Circle().fill(RM.Palette.fundoElevado2).frame(width: 84, height: 84)
            Text(initials).rmText(.numeroM).lineLimit(1).minimumScaleFactor(0.6).frame(width: 70)
        }
        .frame(width: 100, height: 100)
        .frame(width: 104, height: 104)
        .accessibilityHidden(true)
    }
}

/// A Perfil section (`520:1158` etc.): the micro label, then the rows on fundo/elevado, radius 28.
struct ProfileSection<Content: View>: View {
    let title: String
    let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).rmText(.micro, RM.Palette.textoTerciario).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, 20).padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .padding(.top, 26)
    }
}

/// A Perfil row (`520:1161`): title, optional value, chevron; 13 pt above and below.
struct ProfileRow: View {
    let title: String
    var detail: String?
    var value: String?
    var titleColor: Color = RM.Palette.textoPrimario
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).rmText(.subtitulo, titleColor).fixedSize(horizontal: false, vertical: true)
                if let detail { Text(detail).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let value { Text(value).rmText(.detalhe, RM.Palette.textoSecundario) }
            RMIconView(.chevronDireita, size: 16).foregroundStyle(RM.Palette.textoSecundario)
        }
        .padding(.vertical, 13)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
