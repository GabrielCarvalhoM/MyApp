import CoachingPresentation
import Foundation
import Observation

/// Hoje with a change waiting (#163 I12, Figma 20 `575:1671` "Sugestão · aguarda você"): the engine's pending decision shown inline, before
/// and after, with "Aceitar mudança" (`CoachingWriting.accept`) and "Manter como está" (`CoachingWriting.decline`). The UI decides nothing:
/// the rows are the run sessions where the engine's pending plan (`presentation().pending`) differs from the plan in force (`inForce`);
/// strength rows of a proposal are not exposed (K26 / GAP-CORE-03), so no strength diff is shown. "Ver outras opções" has no engine source
/// (no alternatives in the contract) and is not offered. After either answer the app re-reads the plan.
@Observable @MainActor
final class PendingChangeViewModel {
    enum Choice: Equatable { case accept, keep }
    enum Phase: Equatable {
        case idle
        /// An answer is in flight: a second tap does nothing.
        case sending(Choice)
        case done(Choice)
        case failed(String)
    }
    /// One session the proposal changes. `after == nil`: the proposal takes it out of the plan; `before == nil`: the proposal adds it.
    struct Change: Equatable, Identifiable {
        struct Side: Equatable {
            let title: String
            let minutes: Double?
            let date: String
        }
        let id: String
        let before: Side?
        let after: Side?
    }

    private(set) var phase: Phase = .idle
    let decisionId: String
    private let writer: CoachingWriting
    private let reload: () async -> Void

    init(decisionId: String, writer: CoachingWriting, reload: @escaping () async -> Void) {
        self.decisionId = decisionId; self.writer = writer; self.reload = reload
    }

    /// Nothing in flight and nothing answered: the first answer, or another try after a failure (QRE #167 P2: a failure is not terminal).
    var canAnswer: Bool {
        switch phase {
        case .idle, .failed: true
        case .sending, .done: false
        }
    }
    /// Accepting needs a change the athlete can see (never an invisible change confirmed); keeping the plan is always possible.
    func canAccept(_ changes: [Change]) -> Bool { canAnswer && !changes.isEmpty }
    var canKeep: Bool { canAnswer }

    func accept(_ changes: [Change]) async {
        guard canAccept(changes) else { return }
        await answer(.accept)
    }

    func keep() async {
        guard canKeep else { return }
        await answer(.keep)
    }

    private func answer(_ choice: Choice) async {
        phase = .sending(choice)
        let outcome = choice == .accept ? await writer.accept(decisionId: decisionId) : await writer.decline(decisionId: decisionId)
        phase = Self.phase(after: outcome.answer, choice: choice)
        // Answered: the plan is read again. A stale version: the plan is read again too, so the next try carries the record's version.
        if case .done = phase { await reload() } else if case .failed(let code) = phase, code == Self.staleCode { await reload() }
    }

    static let staleCode = "CONFLICT_STALE_VERSION"

    /// Pure: the engine's answer to the athlete's choice.
    static func phase(after a: BoundaryAnswer, choice: Choice) -> Phase { a.ok ? .done(choice) : .failed(a.error?.code.raw ?? "UNKNOWN") }

    /// The run sessions where the pending plan differs from the plan in force, from today on, by date. Pure: only the engine's two plans.
    static func changes(_ p: PresentationSnapshot?, today: String) -> [Change] {
        func index(_ m: [String: RunSessionPresentation]?) -> [String: RunSessionPresentation] {
            Dictionary((m?.values.map { $0 } ?? []).map { ($0.sessionId, $0) }, uniquingKeysWith: { a, b in a.date <= b.date ? a : b })
        }
        guard let pendingMap = p?.pending, !pendingMap.isEmpty else { return [] }
        let before = index(p?.inForce), after = index(pendingMap)
        func side(_ s: RunSessionPresentation?) -> Change.Side? {
            s.map { Change.Side(title: L.code("family", $0.family) ?? L.t("family.RUN"), minutes: $0.estimate?.durationMinutes.flatMap { $0.low == $0.high ? $0.high : nil }, date: $0.date) }
        }
        return Set(before.keys).union(after.keys).compactMap { id -> Change? in
            let b = before[id], a = after[id]
            guard (b?.date ?? a?.date ?? "") >= today else { return nil }
            let same = b != nil && a != nil && b?.date == a?.date && b?.family == a?.family
                && b?.estimate?.durationMinutes == a?.estimate?.durationMinutes
            return same ? nil : Change(id: id, before: side(b), after: side(a))
        }
        .sorted { ($0.before?.date ?? $0.after?.date ?? "", $0.id) < ($1.before?.date ?? $1.after?.date ?? "", $1.id) }
    }

    /// A stale version has its own copy; every other failure is the operational error.
    static func failureKey(_ code: String) -> String { UnavailableDayViewModel.failureKey(code) }
}
