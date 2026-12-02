import CoachingPresentation
import Foundation
import Observation

/// "Não estou 100%" (F08 Situation 1): the condition, the engine's signs for it (`CoachingReading.warningSignSet`), the eligibility screen, the
/// intent, and its one write (`CoachingWriting.submit`). The outcome is the engine's status, read without guessing; the view renders `phase`
/// and forwards the athlete's answers.
///
/// #72: every entry point asks the screen. The engine reads the screen before the signs (`r6-adaptation.mjs`: eligibility gate, then the
/// sign route): without a current screen even a red-flag sign gets ASK `eligibility.currentAssessment`, with no clinical route and no
/// guidance (replay `audits/v1-ios-swiftui-2026-11-26/results/i72-eligibility-rest/`); with it, a lone urgent sign routes at once, the other
/// signs and the intent unanswered. So the send waits for the screen and for nothing else the app could add: the signs come first on screen,
/// the screen right after them, and no other answer gates the send.
@Observable @MainActor
final class NotFeeling100ViewModel {
    /// `blocked` carries the engine's guidance level of the clinical route (#73: URGENT_CARE_ADVISED is shown as such, never lowered).
    /// `held` (#160): the engine's HOLD, an answer (ok) that decides nothing and records nothing; the record keeps it as an open question
    /// (`r6-adaptation.mjs` withReference: HOLD is a pending status, so the plan view is NEEDS_INPUT). Never the operational error.
    enum Outcome: Equatable { case kept, modified, blocked(ClinicalGuidance), needsAnswers, held, failed(String) }
    enum Phase: Equatable {
        case choosingCondition
        /// The condition chosen and the exact set the engine returned for it.
        case answering(WellbeingCondition, WarningSignQuestionSet)
        /// The one request is in flight: a second tap does nothing.
        case submitting(WellbeingCondition, WarningSignQuestionSet)
        case outcome(Outcome)
        /// The engine asked for more (ASK): "Voltar" returns to these questions with every answer and the screen kept.
        case needsAnswers(WellbeingCondition, WarningSignQuestionSet)
    }

    private(set) var phase: Phase = .choosingCondition
    /// Only the asked signs; an unanswered one stays absent ("Sem resposta não conta como não").
    var answers: [String: Bool] = [:]
    /// Answered here, for this declaration only (#68 rule): nothing pre-answered (nil ≠ false), never an earlier screen.
    var eligibility = EligibilityScreen.unanswered
    var intent: WellbeingIntent?
    /// The condition marked on "O que está acontecendo?" (Figma `843:1631`): nothing is marked until the athlete taps one; "Continuar"
    /// then reads its set.
    var selection: WellbeingCondition?
    /// The order of the Figma list (`843:1657`…`843:1680`).
    static let conditionOrder: [WellbeingCondition] = [.unusualFatigue, .mildIndisposition, .mildIllness, .minorDiscomfort, .needRest]

    private let reader: CoachingReading
    private let writer: CoachingWriting
    private let planToday: () -> String?
    /// #175 A: the plan's first day while the plan has not started (`PlanStart.notStarted`), nil once it has.
    private let planStart: () -> String?
    /// The first day of a plan not started yet when the engine held this declaration (read at the answer, not later).
    private(set) var heldBeforeStart: String?
    /// The request last sent, for "Tentar guardar de novo" (`1791:7728`): the same declaration, sent again once.
    @ObservationIgnored private var lastSent: (WellbeingCondition, WarningSignQuestionSet, ReviewRequest)?
    /// The level of the hold the app holds now (`PlanView.clinicalGuidance`, the engine's): the floor of an answer without a view (#73).
    private let holdGuidance: () -> ClinicalGuidance?
    /// The condition last tapped whose set is still loading.
    @ObservationIgnored private var pendingCondition: WellbeingCondition?

    init(reader: CoachingReading, writer: CoachingWriting, planToday: @escaping () -> String?, holdGuidance: @escaping () -> ClinicalGuidance?,
         planStart: @escaping () -> String? = { nil }) {
        self.reader = reader; self.writer = writer; self.planToday = planToday; self.holdGuidance = holdGuidance; self.planStart = planStart
    }

    var questionSet: WarningSignQuestionSet? {
        switch phase {
        case .answering(_, let s), .submitting(_, let s): s
        case .choosingCondition, .outcome, .needsAnswers: nil
        }
    }

    var sending: Bool { if case .submitting = phase { true } else { false } }

    /// The questions are on screen, the screen is answered and the plan gives the day. Unanswered signs and the intent never gate it: the
    /// engine asks them itself, and a red-flag sign must not wait for them.
    var canSend: Bool { request() != nil }

    /// The intents the engine accepts for the chosen condition (an illness offers no near-normal week).
    var intents: [WellbeingIntent] { questionSet?.intents.compactMap(WellbeingIntent.init(rawValue:)) ?? [] }

    /// Reads the engine's set for `condition`; a failed read keeps the condition list on screen. The latest tap wins: a set that arrives
    /// for a condition no longer pending is dropped, so the questions shown are always those of the condition last chosen.
    func choose(_ condition: WellbeingCondition) async {
        guard case .choosingCondition = phase else { return }
        pendingCondition = condition
        let read = await reader.warningSignSet(condition: condition.rawValue)
        guard pendingCondition == condition, case .choosingCondition = phase else { return }
        pendingCondition = nil
        guard case .success(let set) = read else { return }
        answers = [:]
        lastSet = set
        phase = .answering(condition, set)
    }

    /// A set is being read: the options and "Continuar" wait (QRE #131 P3-3).
    private(set) var reading = false

    /// "Continuar": reads the set of the marked condition (nothing marked, nothing read; one read at a time).
    func continueWithSelection() async {
        guard let selection, !reading else { return }
        reading = true
        defer { reading = false }
        await choose(selection)
    }

    /// The asked signs all answered "não" (the kept screen's "nenhum sinal" line); false while any is unanswered or "sim".
    var allAnsweredNo: Bool {
        guard let set = lastSet else { return false }
        return !set.warningSigns.isEmpty && set.warningSigns.allSatisfy { answers[$0] == false }
    }
    /// The set of the last condition read (kept after the outcome for the kept screen's count).
    private(set) var lastSet: WarningSignQuestionSet?

    /// Sends the declaration once. `apply` wraps the change to the outcome (the view's animation; plain in tests).
    func send(applying apply: (_ change: () -> Void) -> Void = { $0() }) async {
        guard case .answering(let condition, let set) = phase, let request = request() else { return }
        await send(request, condition: condition, set: set, applying: apply)
    }

    /// The plan's today (the not-saved screen's eyebrow).
    var planDay: String? { planToday() }

    /// "Tentar guardar de novo" after the engine held the declaration (nothing recorded): the same request, once.
    func retryHeld(applying apply: (_ change: () -> Void) -> Void = { $0() }) async {
        guard phase == .outcome(.held), let (condition, set, request) = lastSent else { return }
        await send(request, condition: condition, set: set, applying: apply)
    }

    private func send(_ request: ReviewRequest, condition: WellbeingCondition, set: WarningSignQuestionSet, applying apply: (_ change: () -> Void) -> Void) async {
        phase = .submitting(condition, set)
        lastSent = (condition, set, request)
        let before = planStart()
        let out = await writer.submit(request)
        apply {
            let o = Self.outcome(out.answer, floor: holdGuidance())
            heldBeforeStart = o == .held ? before : nil
            phase = o == .needsAnswers ? .needsAnswers(condition, set) : .outcome(o)
        }
    }

    /// "Voltar" after the engine asked for more: the same draft (the signs, the intent and the screen answered here).
    func back() {
        guard case .needsAnswers(let condition, let set) = phase else { return }
        phase = .answering(condition, set)
    }

    /// The request exactly as the shared types encode it (asked signs only; unanswered omitted) with the screen answered here, dated the
    /// plan's today (never the device's, #59). Nil until the screen is answered, and while no plan gives the day (the draft waits).
    func request() -> ReviewRequest? {
        guard case .answering(let condition, let set) = phase, let today = planToday(), let screen = eligibility.dated(today) else { return nil }
        return Self.makeRequest(condition: condition, set: set, answers: answers, intent: intent, screen: screen)
    }

    /// Asked signs only (a sign outside the engine's set is refused by `SignAnswers`), unanswered omitted, the screen as dated by the caller.
    static func makeRequest(condition: WellbeingCondition, set: WarningSignQuestionSet, answers: [String: Bool], intent: WellbeingIntent?,
                            screen: EligibilityScreen) -> ReviewRequest? {
        guard var decl = try? WellbeingDeclaration(condition: condition, set: set, intent: intent) else { return nil }
        for (k, v) in answers { try? decl.warningSigns.answer(k, v) }
        return ReviewRequest(.notFeeling100(decl, reports: []), eligibility: screen)
    }

    /// The engine's answer, read without guessing: only KEEP is "the plan stays"; HOLD is the engine's own answer (#160: before week 1 the
    /// engine holds the declaration, replay `results/i158-fixes/scratch/i160-hold-before-week1.mjs`); an unknown status fails closed.
    /// `floor`: the hold's level, for an answer without a view (`BoundaryAnswer.clinicalGuidance(floor:)`).
    static func outcome(_ a: BoundaryAnswer, floor: ClinicalGuidance? = nil) -> Outcome {
        guard a.ok else { return .failed(a.error?.code.raw ?? "UNKNOWN") }
        if let g = a.clinicalGuidance(floor: floor) { return .blocked(g) }
        switch a.status?.raw {
        case "ASK": return .needsAnswers
        case "KEEP": return .kept
        case "MODIFY": return .modified
        // QRE #165 P2: an answer without a view tells no plan state; the hold the app holds stands (never lowered to `held`), and
        // without one only the engine's NEEDS_INPUT view is `held`; anything else fails closed.
        case "HOLD": return floor.map { .blocked($0) } ?? (a.view?.state == .needsInput ? .held : .failed("HOLD"))
        default: return .failed(a.status?.raw ?? "UNRECOGNIZED")
        }
    }
}
