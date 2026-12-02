import Accessibility
import CoachingPresentation
import SwiftUI

/// The engine's URGENT_CARE_ADVISED level (#73), shown distinctly from the professional-assessment banner. Its copy is INTERIM
/// (CLINICAL_HUMAN_REQUIRED, G04, #87): a care-seeking level only, never a diagnosis or a treatment.
///
/// `underHeadline` (Hoje, #99): the screen's headline is the urgent instruction, and the card is Figma `805:518` exactly: opaque
/// fundo/elevado, 1.5 pt "agora" outline, the "URGENTE" label (`805:519`) its only red, the emergency line and that the app does not
/// diagnose. Elsewhere (a flow's result, the session, the run) no headline carries the instruction, so the card keeps the #73 styling
/// (filled safety card, strong red border, the instruction as its title) until a Figma decision covers those contexts (QRE P2-1, #99).
/// VoiceOver reads it as one element, first in its container, and it is announced when it appears (a result that replaces a form is not
/// otherwise read until the athlete moves focus). A banner that stands for a hold (Today, session detail, the run screen) passes
/// `announceKey` (`key(for:)`): that urgent level is announced once, not at every reappearance of the screen; a result banner and the run
/// screen pass none (the run screen's banner appears once per gate).
struct UrgentCareBanner: View {
    let reportKept: Bool
    var underHeadline = false
    /// The #73 card's own action (Hoje's readiness declaration while the #99 copy is pending translation, QRE P1); none elsewhere.
    var actionTitle: String?
    var action: (() -> Void)?
    var announceKey: String?

    /// The urgent levels already announced in this process.
    @MainActor private static var announced: Set<String> = []

    /// One key per urgent level of a hold: its start, and the decision that set the urgent level when the view names it (the last decision,
    /// carrying URGENT_CARE_ADVISED). A hold that goes urgent, then professional (#79), then urgent again is announced again (QRE P3-c). When
    /// the last decision carries no urgent level (e.g. a later ASK), the key is the standing hold's: announced at most once more.
    static func key(for plan: PlanView) -> String {
        let last = plan.lastDecision
        let setBy = last?.guidance?.level.raw == ClinicalGuidance.urgentCode ? last?.decisionId ?? "" : "standing"
        return "hold:" + (plan.hold?.since ?? "") + ":" + setBy
    }

    /// Whether an appearance with `key` announces: always without a key; with one, only the first time.
    @MainActor static func claimAnnouncement(_ key: String?) -> Bool {
        guard let key else { return true }
        return announced.insert(key).inserted
    }

    private var title: String { L.t(underHeadline ? "hold.urgent.title.interim" : "state.blocked.urgent.title.interim") }
    private var message: String {
        if underHeadline { return L.t("hold.urgent.body.interim") }
        return L.t(reportKept ? "state.blocked.urgent.body.interim" : "state.blocked.urgent.body.interim.reportNotKept")
    }
    /// The #73 card, where no headline carries the instruction (unchanged by #99), with its own action when one is given.
    private var standalone: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    RMIconView(.pausa, size: 18).foregroundStyle(RM.Palette.negativo)
                    Text(L.t("state.blocked.title")).rmText(.micro, RM.Palette.negativo)
                }
                Text(title).rmText(.titulo).fixedSize(horizontal: false, vertical: true)
                Text(message).rmText(.corpo).fixedSize(horizontal: false, vertical: true)
            }
            .modifier(UrgentElement())
            if let actionTitle, let action { RMButton(actionTitle, kind: .now, action: action).accessibilityIdentifier("hold-declare") }
        }
        .padding(RM.Space.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RM.Palette.negativoSuave, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(RM.Palette.negativo, lineWidth: 2))
    }

    /// What VoiceOver announces: on Hoje the headline's instruction first, so the announcement never lacks it.
    private var spoken: String { (underHeadline ? L.t("today.hero.urgent.interim") + ". " : "") + title + ". " + message }

    var body: some View {
        // A container around the one combined element, so an identifier a caller puts on the banner (e.g. "session-urgent") never replaces
        // "guidance-urgent".
        VStack(spacing: 0) {
            if underHeadline {
                SafetyCard(label: L.t("hold.urgent.label.interim"), title: title, message: message).modifier(UrgentElement())
            } else {
                standalone
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(1)
        .task {
            // After the screen change settles, so the announcement is not cut by VoiceOver's own reading of the new screen. A banner gone
            // before that (the task cancelled) announces nothing.
            guard (try? await Task.sleep(for: .milliseconds(700))) != nil else { return }
            guard Self.claimAnnouncement(announceKey) else { return }
            var text = AttributedString(spoken)
            text.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(text).post()
        }
    }
}

/// The outlined card of a hold on Hoje (Figma 72 `805:451` / `805:518`): fundo/elevado, opaque, 1.5 pt "agora" outline, radius 20. An
/// optional micro label in estado/negativo (only the urgent level has one), the instruction, then the detail.
struct SafetyCard: View {
    var label: String?
    let title: String
    let message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let label { Text(label).rmText(.micro, RM.Palette.negativo) }
            Text(title).rmText(.subtitulo).fixedSize(horizontal: false, vertical: true)
            if !message.isEmpty { Text(message).rmText(.detalhe, RM.Palette.textoSecundario).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RM.Palette.fundoElevado, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(RM.Palette.agora, lineWidth: 1.5))
    }
}

/// The urgent text as one VoiceOver element, read first, under the identifier the tests and the announcement use.
private struct UrgentElement: ViewModifier {
    func body(content: Content) -> some View {
        content.accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader).accessibilityIdentifier("guidance-urgent")
    }
}

/// QRE #188 P1-1 (SSCTR #161 C6, defence in depth): before the plan's first day the safety path stays closed (`PlanStart.changesOpen`,
/// `PreStartSafetyGate`): the engine would hold a warning sign there with no clinical route (#161). Where an athlete answers a symptom or a
/// warning sign in that window, the app asks the engine's five urgent signs on the screen (`PreStartSignsBlock`, SSCTR_PRESTART_NOTICE C1) and,
/// for one urgent sign "sim", says the existing interim instruction instead of opening "Não estou 100%": stop and seek care. Existing copy only (the #99 urgent card), no plan claim, nothing sent for it; the
/// report around it stays. Announced once when it appears.
struct PreStartUrgentNotice: View {
    /// The copy keys in `localization` (QRE #188 P2-a, the #99 precedent): the #99 card where it is translated; elsewhere the #73 title alone,
    /// translated and with no plan claim ("Seek urgent medical care"), never a Portuguese line in another language.
    static func keys(in localization: String = L.localization) -> (label: String?, title: String, lines: [String]) {
        let full = ["hold.urgent.label.interim", "today.hero.urgent.interim", "hold.urgent.title.interim", "hold.urgent.body.interim"]
        guard L.translated(full, in: localization) else { return (nil, "state.blocked.urgent.title.interim", []) }
        return ("hold.urgent.label.interim", "today.hero.urgent.interim", ["hold.urgent.title.interim", "hold.urgent.body.interim"])
    }
    private var message: String { Self.keys().lines.map(L.t).joined(separator: ". ") }

    var body: some View {
        let k = Self.keys()
        SafetyCard(label: k.label.map(L.t), title: L.t(k.title), message: message)
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("prestart-urgent")
            .task {
                guard (try? await Task.sleep(for: .milliseconds(700))) != nil else { return }
                var text = AttributedString([L.t(k.title), message].filter { !$0.isEmpty }.joined(separator: ". "))
                text.accessibilitySpeechAnnouncementPriority = .high
                AccessibilityNotification.Announcement(text).post()
            }
    }
}
