import CoachingPresentation
import Foundation

/// What the record keeps of a session, or of one voice of it (#186). `completed` is not always the athlete's word: for strength the contract
/// derives it (every prescribed set stated, CoachingCore `bindObservations`), and a run "Fiz só uma parte" also sends false. So a not-completed
/// record with something stated is `partial`: the screens say only what was declared, never "Não feito" and never "Parcial" (the Figma's
/// "Parcial" (`684:2739`, `682:1495`) waits for the engine's partial field, FD-3 / CCP-PLAN-1 #135). `notDone` is a not-completed record with
/// nothing stated: the athlete's own "não fiz".
///
/// Stated: minutes above zero, a set with repetitions or a load, a declared or measured distance above zero, a stop reason or an effort
/// (RPE). A device voice that measured a distance on a not-completed record is `partial` too: the device saw a session happen, and the
/// distance stays the device's (`DistanceText` "medidos"), never the athlete's. The single rule of Histórico, Plano (`WeekSummary`: partial is
/// `stopped`) and both day marks (QRE #198 P2-1).
enum HistoryLogged: Equatable {
    case done, partial, notDone

    static func of(completed: Bool, minutes: Double?, exercises: [LoggedExercise]?, measuredKm: Double?, declaredKm: Double?,
                   stopReason: Code?, rpe: Double?) -> HistoryLogged {
        if completed { return .done }
        let stated = (minutes ?? 0) > 0 || statedSets(exercises) > 0 || (measuredKm ?? 0) > 0 || (declaredKm ?? 0) > 0 || stopReason != nil || rpe != nil
        return stated ? .partial : .notDone
    }

    /// The sets the record keeps as stated: with repetitions or a load (an empty set says nothing).
    static func statedSets(_ exercises: [LoggedExercise]?) -> Int {
        (exercises ?? []).reduce(0) { $0 + $1.sets.filter { $0.reps != nil || $0.load != nil }.count }
    }
}

extension LoggedEntry {
    var logged: HistoryLogged {
        .of(completed: completed, minutes: minutes, exercises: exercises, measuredKm: measuredKm, declaredKm: declaredKm, stopReason: stopReason, rpe: rpe)
    }
}

extension LoggedVoice {
    var logged: HistoryLogged {
        .of(completed: completed, minutes: minutes, exercises: exercises, measuredKm: measuredKm, declaredKm: declaredKm, stopReason: stopReason, rpe: rpe)
    }
}

extension HistoryRowDetail {
    /// Minutes as the record keeps them, or nothing: zero or less is never shown as a duration.
    static func minutes(_ m: Double?) -> Double? { m.flatMap { $0 > 0 ? $0 : nil } }

    /// The first line of a voice in the row's detail: "Feito · 27 min", "Não feito", or for a partial log only its minutes ("30 min"); the
    /// sets follow as logged, the distances in `DistanceText`, the stop and the effort on their own lines.
    static func voice(_ v: LoggedVoice) -> String {
        let status: String?
        switch v.logged {
        case .done: status = L.t("today.card.done")
        case .notDone: status = L.t("history.notDone")
        case .partial: status = nil
        }
        return [status, minutes(v.minutes).map { L.f("common.minutes", Fmt.minutes($0)) }].compactMap { $0 }.joined(separator: " · ")
    }
}
