import Foundation
import IntegrationContracts
import CoachingPresentation

// CCP-ONB-2 (#125): the host-held onboarding and report states of CoachingPresentation/OnboardingHostState.swift.
// - D24: the clinical outcome of an onboarding, kept in the athlete's signals file (durable, fail closed, erased with the account).
// - D04: the race window, read from the frozen intake reader through the shared facade (`raceWindow`).
// - #114 A6: the athlete's unsent report drafts, a side file of their own (`drafts-<tag>.json`), atomic writes under the athlete's lock.
// Nothing here calls the engine to enrol, decide or record: no engine state is invented.

extension CoachingHost {
    static let clinicalRetentionCode = "CLINICAL_RETENTION"
    static let retentionReleasedBy: [Code] = ["ACCOUNT_ERASURE"]

    // MARK: D24 clinical retention

    /// Whether this athlete has a record on this install (an enrolment happened).
    var hasOwnRecord: Bool { FileManager.default.fileExists(atPath: store.file(athleteId).path) }

    /// The retention as it stands now: the kept clinical outcome, or (QRE P2-1) an onboarding that was sent and never resolved with no record
    /// on this install — fail closed, held as retained. A stale in-flight marker WITH a record (the enrolment happened) is cleared.
    func currentRetention() -> HostSignals.Retention?? {
        signals.flush()
        if signals.unreadable { return .none }
        if signals.current.onboardingInFlight, hasOwnRecord { signals.update { $0.onboardingInFlight = false } }
        if let r = signals.current.onboardingRetention { return .some(r) }
        return .some(signals.current.onboardingInFlight ? HostSignals.Retention(since: nil) : nil)
    }

    /// Under the athlete's lock, just before the onboarding is sent (QRE P3-1): a retention (or unreadable signals) sends nothing; otherwise
    /// the durable "onboarding in flight" marker is written first (QRE P2-1, as restart's `pendingIntake`), or nothing is sent.
    func onboardingMark() -> Write? {
        guard let r = currentRetention() else {
            let a = Self.hostFailure(HostCode.hostUnavailable, "The safety state of this install cannot be read now; nothing was sent")
            return Write(answer: a, outcome: outcome(a))
        }
        if r != nil {
            let a = Self.hostFailure(Self.clinicalRetentionCode, "A clinical retention from an earlier onboarding stands on this install; nothing was sent", state: "BLOCKED")
            return Write(answer: a, outcome: outcome(a))
        }
        return signals.updateOrDiscard({ $0.onboardingInFlight = true }) ? nil : notDurable()   // nothing sent → no marker kept
    }
    /// The onboarding's answer resolves the marker: CLINICAL_HUMAN_REQUIRED with no enrolment becomes the retention (never an enrolment); any
    /// other answer clears it. A retention that cannot be made durable answers PERSISTENCE_FAILURE: the marker left on disk keeps it retained.
    func resolveOnboarding(_ answer: BoundaryAnswer?, since day: String) -> Write? {
        let clinical = answer?.planOutcome == .clinicalHumanRequired && answer?.enrolled != true
        let ok = signals.update { if clinical { $0.onboardingRetention = HostSignals.Retention(since: day) }; $0.onboardingInFlight = false }
        guard clinical, !ok else { return nil }
        let a = Self.hostFailure("PERSISTENCE_FAILURE", "The clinical outcome could not be saved on this device; the onboarding stays retained", state: "BLOCKED")
        return Write(answer: a, outcome: outcome(a))
    }

    public func onboardingRetention() async -> Result<OnboardingRetention?, BoundaryError> {
        await onQueue {
            guard let r = self.currentRetention() else { return .failure(BoundaryError(code: Code(raw: HostCode.hostUnavailable))) }
            return .success(r.map {
                OnboardingRetention(status: $0.since == nil ? "ONBOARDING_UNCONFIRMED" : "CLINICAL_HUMAN_REQUIRED", since: $0.since, releasedBy: Self.retentionReleasedBy)
            })
        }
    }

    /// On open (QRE P3-3): a health-facts erasure of the drafts left pending is completed, and a stale in-flight marker with a record cleared.
    func settleOnOpen() {
        try? drafts.withLock { self.drafts.settlePendingErasure() }
        _ = currentRetention()
    }

    // MARK: D04 race window

    public func raceWindow(kind: String, startDate: String) async -> Result<RaceWindow, BoundaryError> {
        let a = await onQueue { self.perform("raceWindow", [("kind", JSONText.string(kind)), ("startDate", JSONText.string(startDate))], clockRule: .read) }
        return Self.result(a, RaceWindow.self)
    }

    // MARK: #114 A6 report drafts

    public func reportDrafts() async -> Result<[ReportDraft], BoundaryError> {
        await onQueue { self.drafts.readLocked().map { $0.sorted { $0.key < $1.key } } }
    }
    public func saveReportDraft(_ draft: ReportDraft) async -> Result<Void, BoundaryError> {
        await onQueue {
            guard Self.validKey(draft.key) else { return .failure(BoundaryError(code: "INVALID_REQUEST", field: "key")) }
            guard draft.payload.count <= ReportDraft.maxPayloadBytes else { return .failure(BoundaryError(code: "LIMIT_EXCEEDED", field: "payload")) }
            return self.drafts.change { list in
                if let i = list.firstIndex(where: { $0.key == draft.key }) { list[i] = draft; return nil }
                guard list.count < ReportDraft.maxDrafts else { return BoundaryError(code: "LIMIT_EXCEEDED", field: "drafts") }   // never drop another
                list.append(draft); return nil
            }
        }
    }
    public func discardReportDraft(key: String) async -> Result<Void, BoundaryError> {
        await onQueue { self.drafts.change { list in list.removeAll { $0.key == key }; return nil } }
    }
    static func validKey(_ k: String) -> Bool {
        !k.isEmpty && k.count <= ReportDraft.maxKeyLength && !k.unicodeScalars.contains { $0.value < 0x20 }
    }
}

/// The drafts file of one athlete. Read again under the athlete's lock before every change (another process may have written); an unreadable
/// file is never overwritten (fail closed: reads and writes answer RECORD_UNAVAILABLE); nothing is written for an erased athlete.
final class DraftStore {
    let file: URL
    /// The athlete's lock (the host's `NativeStore.withLock`, re-entrant on the engine queue).
    var withLock: (() throws -> Void) throws -> Void = { try $0() }
    var erased: () -> Bool = { false }
    /// Tests only: returns false to make the next write fail.
    var writeHook: (() -> Bool)?
    /// Tests only: returns false to make the next removal of the file fail.
    var removeHook: (() -> Bool)?
    /// The health-facts erasure's marker (the athlete's signals): `erasurePending` reads it (nil: the signals cannot be read, so it is unknown),
    /// `releaseErasure` clears it once the file is gone.
    var erasurePending: () -> Bool? = { false }
    var releaseErasure: () -> Void = {}
    private struct Disk: Codable { var version = 1; var drafts: [ReportDraft] }
    static let unavailable = BoundaryError(code: "RECORD_UNAVAILABLE")

    init(file: URL) { self.file = file }
    /// Whether a drafts file is on disk (read under the athlete's lock by the erasure, which marks it only then: no file, nothing to erase).
    var exists: Bool { FileManager.default.fileExists(atPath: file.path) }

    /// A pending health-facts erasure is completed before anything else: the file goes, then the marker. Returns whether none is pending now.
    @discardableResult
    func settlePendingErasure() -> Bool {
        guard let pending = erasurePending() else { return false }      // unknown: nothing is read and nothing is removed
        guard pending else { return true }
        if removeHook?() != false { try? FileManager.default.removeItem(at: file) }
        // QRE P3-3: a temporary a writer left (it holds the same drafts) goes too; a folder that cannot be listed leaves the erasure pending.
        let dir = file.deletingLastPathComponent(), prefix = ".\(file.lastPathComponent)."
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return false }
        for n in names where n.hasPrefix(prefix) && n.hasSuffix(".tmp") { try? FileManager.default.removeItem(at: dir.appendingPathComponent(n)) }
        let left = (try? FileManager.default.contentsOfDirectory(atPath: dir.path))?.contains { $0.hasPrefix(prefix) && $0.hasSuffix(".tmp") } ?? true
        guard !FileManager.default.fileExists(atPath: file.path), !left else { return false }
        releaseErasure(); return true
    }
    /// `read` under the athlete's lock (QRE P3-2: the erasure's completion and the read see one state of the file).
    func readLocked() -> Result<[ReportDraft], BoundaryError> {
        var r: Result<[ReportDraft], BoundaryError> = .failure(Self.unavailable)
        do { try withLock { r = self.read() } } catch { return .failure(BoundaryError(code: Code(raw: HostCode.hostUnavailable))) }
        return r
    }
    func read() -> Result<[ReportDraft], BoundaryError> {
        guard settlePendingErasure() else { return .failure(Self.unavailable) }      // never read drafts an erasure asked to remove
        guard FileManager.default.fileExists(atPath: file.path) else { return .success([]) }
        guard let d = try? Data(contentsOf: file), let disk = try? JSONDecoder().decode(Disk.self, from: d), disk.version == 1 else { return .failure(Self.unavailable) }
        return .success(disk.drafts)
    }
    /// `f` edits the list (or refuses with an error); the result is on disk when this returns `.success`.
    func change(_ f: @escaping (inout [ReportDraft]) -> BoundaryError?) -> Result<Void, BoundaryError> {
        var out: Result<Void, BoundaryError> = .failure(Self.unavailable)
        do {
            try withLock { out = {
                if self.erased() { return .failure(BoundaryError(code: "GONE")) }
                guard case .success(var list) = self.read() else { return .failure(Self.unavailable) }
                if let e = f(&list) { return .failure(e) }
                if self.writeHook?() == false { return .failure(BoundaryError(code: "PERSISTENCE_FAILURE")) }
                if list.isEmpty { try? FileManager.default.removeItem(at: self.file); return FileManager.default.fileExists(atPath: self.file.path) ? .failure(BoundaryError(code: "PERSISTENCE_FAILURE")) : .success(()) }
                guard let d = try? JSONEncoder().encode(Disk(drafts: list)) else { return .failure(BoundaryError(code: "PERSISTENCE_FAILURE")) }
                do { try AtomicFile.write(d, to: self.file) } catch { return .failure(BoundaryError(code: "PERSISTENCE_FAILURE")) }
                if self.erased() { try? FileManager.default.removeItem(at: self.file); return .failure(BoundaryError(code: "GONE")) }
                return .success(())
            }() }
        } catch { return .failure(BoundaryError(code: Code(raw: HostCode.hostUnavailable))) }
        return out
    }
}
