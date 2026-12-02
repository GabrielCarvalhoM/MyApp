import Foundation

/// SSCTR_PRESTART_NOTICE (02/12) C1/C4/C7, before the plan's first day with the safety gate closed: a "Sim" asks the engine's five urgent
/// signs on the screen itself (the engine's `URGENT_SIGNS`, `CoachingCore/src/v1-f08.mjs`, in its order) and the level follows the answers:
/// one urgent "sim" is urgent care; every line "não" is the neutral line; a line unanswered is never "não" (#68). Never two levels at once:
/// the highest answered wins (urgent sign > eligibility flag > neutral). Nothing here is sent (C2): the answers stay on the screen.
enum PreStartSigns {
    /// W2, W3, W4, W5, X1, as the engine orders them.
    static let urgent = ["chestPainPressureOrTightness", "breathlessAtRest", "palpitationsAtRest", "faintingOrDizziness",
                         "breathlessChestDizzyOrRacingWithExercise"]

    enum Guidance: Equatable {
        /// Nothing asked and nothing to say.
        case none
        /// The lines are on screen and not all answered: nothing decided, "Salvar" waits.
        case ask
        /// Every line "não": the neutral line, no "Urgente", no announcement.
        case neutral
        /// An eligibility flag "sim" the engine did not route before the start: the professional-assessment banner (C6, C8).
        case professional
        /// One urgent sign "sim": `PreStartUrgentNotice` as it is, never weakened.
        case urgent
    }

    static func anyUrgentYes(_ signs: [String: Bool]) -> Bool { urgent.contains { signs[$0] == true } }
    /// Every line answered (an unanswered line is never "não").
    static func complete(_ signs: [String: Bool]) -> Bool { urgent.allSatisfy { signs[$0] != nil } }

    static func guidance(asked: Bool, signs: [String: Bool], eligibilityFlag: Bool) -> Guidance {
        if anyUrgentYes(signs) { return .urgent }
        if eligibilityFlag { return .professional }
        guard asked else { return .none }
        return complete(signs) ? .neutral : .ask
    }
}
