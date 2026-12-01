import CoachingPresentation
import Foundation

/// A logged load change between comparable strength records (Histórico `687:2345` "O que mudou", Progresso `728:355` "Cargas principais"):
/// only the same exercise at the same repetitions and in the same unit, as the record keeps them. Descriptive only: no recommendation, no
/// estimate of maximal strength, no unit converted. A load the record does not keep is never shown.
struct LoadProgress: Equatable {
    struct Session: Equatable { let date: String; let top: Double; let sets: Int }
    let exerciseId: String
    let reps: Int
    let unit: String
    /// TOTAL, PER_HAND, SINGLE_IMPLEMENT, MACHINE_STACK (or nil, as logged): 20 kg per hand is never compared with 40 kg total.
    let convention: String?
    /// Oldest first; one element per completed report (the heaviest logged set at these repetitions).
    let sessions: [Session]

    var first: Session { sessions[0] }
    var latest: Session { sessions[sessions.count - 1] }
    /// Two different days to compare; with one, the load is shown without a change.
    var compared: Bool { sessions.count > 1 && first.date != latest.date }
    var delta: Double { latest.top - first.top }

    /// Per exercise, the repetitions/unit pair the record holds most often (ties: the most recent), ordered by how often the exercise was
    /// logged and then by its first appearance. Superseded and not-completed reports are left out.
    static func from(_ entries: [LoggedEntry]) -> [LoadProgress] {
        let done = entries.filter { !$0.superseded && $0.completed }
            .sorted { ($0.date, $0.observedAt ?? "") < ($1.date, $1.observedAt ?? "") }
        struct Key: Hashable { let id: String; let reps: Int; let unit: String; let convention: String? }
        var byKey: [Key: [Session]] = [:]
        var order: [String] = []
        for e in done {
            for ex in e.exercises ?? [] {
                var tops: [Key: (Double, Int)] = [:]
                for s in ex.sets {
                    guard let reps = s.reps, reps > 0, let load = s.load, load.unit.raw != "BODYWEIGHT" else { continue }
                    let k = Key(id: ex.id, reps: reps, unit: load.unit.raw, convention: load.convention?.raw)
                    let cur = tops[k] ?? (load.value, 0)
                    tops[k] = (max(cur.0, load.value), cur.1 + 1)
                }
                for (k, v) in tops {
                    byKey[k, default: []].append(Session(date: e.date, top: v.0, sets: v.1))
                    if !order.contains(k.id) { order.append(k.id) }
                }
            }
        }
        let best: [LoadProgress] = order.compactMap { id in
            byKey.filter { $0.key.id == id }
                // Most logged, then most recent, then (deterministic) fewer reps, unit and convention.
                .max { a, b in
                    (a.value.count, a.value.last?.date ?? "", -a.key.reps, a.key.unit, a.key.convention ?? "")
                        < (b.value.count, b.value.last?.date ?? "", -b.key.reps, b.key.unit, b.key.convention ?? "")
                }
                .map { LoadProgress(exerciseId: id, reps: $0.key.reps, unit: $0.key.unit, convention: $0.key.convention, sessions: $0.value) }
        }
        return best.enumerated().sorted { ($0.element.sessions.count, -$0.offset) > ($1.element.sessions.count, -$1.offset) }.map(\.element)
    }
}

extension LoadProgress {
    var name: String { L.code("exercise", Code(raw: exerciseId)) ?? exerciseId }
    /// "kg" / "lb", as logged, with the load convention when the record names one ("kg por mão").
    var unitText: String { unit.lowercased() + (L.code("convention", convention.map { Code(raw: $0) }).map { " " + $0 } ?? "") }
    var loadText: String { Fmt.number(latest.top, fraction: 1) }
    /// "+2,5 kg" / "−2,5 kg"; nil when unchanged or not compared.
    var deltaText: String? {
        guard compared, delta != 0 else { return nil }
        return (delta > 0 ? "+" : "−") + Fmt.number(abs(delta), fraction: 1) + " " + unitText
    }
}
