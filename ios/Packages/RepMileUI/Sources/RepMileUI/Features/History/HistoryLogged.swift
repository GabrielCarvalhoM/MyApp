import CoachingPresentation
import Foundation

/// What the record keeps of a session, or of one voice of it, for Histórico (#186). `completed` is not always the athlete's word: for strength
/// the contract derives it (every prescribed set stated, CoachingCore `bindObservations`), and a run "Fiz só uma parte" also sends false. So a
/// not-completed record with something stated (minutes, a set, a distance) is `partial`: the screens say only what was declared, never "Não
/// feito" and never "Parcial" (the Figma's "Parcial" (`684:2739`, `682:1495`) waits for the engine's partial field, FD-3 / CCP-PLAN-1 #135; the
/// same interim as Plano's `stopped` row). `notDone` is a not-completed record with nothing stated: the athlete's own "não fiz".
enum HistoryLogged: Equatable {
    case done, partial, notDone

    static func of(completed: Bool, minutes: Double?, exercises: [LoggedExercise]?, measuredKm: Double?, declaredKm: Double?) -> HistoryLogged {
        if completed { return .done }
        let stated = (minutes ?? 0) > 0 || (exercises ?? []).contains { !$0.sets.isEmpty } || (measuredKm ?? 0) > 0 || (declaredKm ?? 0) > 0
        return stated ? .partial : .notDone
    }
}

extension LoggedEntry {
    var logged: HistoryLogged { .of(completed: completed, minutes: minutes, exercises: exercises, measuredKm: measuredKm, declaredKm: declaredKm) }
}

extension LoggedVoice {
    var logged: HistoryLogged { .of(completed: completed, minutes: minutes, exercises: exercises, measuredKm: measuredKm, declaredKm: declaredKm) }
}

extension HistoryRowDetail {
    /// The first line of a voice in the row's detail: "Feito · 27 min", "Não feito", or for a partial log only its minutes ("30 min"); the
    /// sets follow as logged, the distances in `DistanceText`.
    static func voice(_ v: LoggedVoice) -> String {
        let status: String?
        switch v.logged {
        case .done: status = L.t("today.card.done")
        case .notDone: status = L.t("history.notDone")
        case .partial: status = nil
        }
        return [status, v.minutes.map { L.f("common.minutes", Fmt.minutes($0)) }].compactMap { $0 }.joined(separator: " · ")
    }
}
