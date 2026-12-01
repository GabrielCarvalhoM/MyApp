import Foundation

// CCP-ONB-2 (#125, additive): three host-held states the onboarding and the report screens need and the frozen engine does not keep.
// Field by field: audits/v1-ios-integration-2026-11-26/results/i125-ccp-onb2/CCP-ONB-2.md. Every new port has a default implementation, so
// an implementation written before this change (front C's fixture provider) still compiles; the defaults answer NOT_SUPPORTED, never a value.

/// D04: the race dates the engine accepts, READ FROM the frozen intake reader (`Facade/app-projections.mjs raceWindow`). The UI never repeats
/// the engine's day rules: it offers the dates between `earliestDate` and `latestDate` and derives `weeks` as the shortest `byWeeks` entry
/// whose window holds the date. `limited == false`: the engine refuses no date for this kind (a marathon outside the window becomes the
/// preparatory plan, `WeekPlanProjection.marathon`). `supported == false`: the kind is not a V1 event.
public struct RaceWindow: Decodable, Equatable, Sendable {
    public let kind: String
    public let startDate: String
    public let supported: Bool
    public let limited: Bool
    /// The plan lengths the engine accepts (4, 8, 12, 16 today).
    public let planWeeks: [Int]
    public let byWeeks: [RaceWindowForWeeks]
    public let minDays: Int?
    public let maxDays: Int?
    public let earliestDate: String?
    public let latestDate: String?
}
public struct RaceWindowForWeeks: Decodable, Equatable, Sendable {
    public let weeks: Int
    public let limited: Bool
    public let minDays: Int?
    public let maxDays: Int?
    public let earliestDate: String?
    public let latestDate: String?
}

/// D24: the engine answered an onboarding CLINICAL_HUMAN_REQUIRED (`enrolled: false`; it records nothing), and the host keeps that outcome on
/// this install ("Hoje · retido por segurança", 1491:8646). It is not an enrolment: `plan` stays NOT_ENROLLED. While it stands, `onboard` sends
/// nothing and answers CLINICAL_RETENTION (Figma 838:3756: redoing the onboarding does not release it; SSCTR C4: the draft is never resent).
/// Kept across relaunches; erased with the account. `releasedBy` names what releases it on this install today: the account erasure only —
/// the engine has no readiness declaration for an athlete without a record (CCP-ONB-2 §D24; decision pending, never invented here).
public struct OnboardingRetention: Decodable, Equatable, Sendable {
    /// CLINICAL_HUMAN_REQUIRED (the engine's answer, kept), or ONBOARDING_UNCONFIRMED (QRE P2-1: an onboarding was sent and its answer was
    /// never resolved on this install, and no record exists: held as retained, fail closed). The UI shows "Hoje · retido" for both.
    public let status: Code
    /// The plan-local day of the engine's answer; nil for ONBOARDING_UNCONFIRMED.
    public let since: String?
    public let releasedBy: [Code]
    public init(status: Code, since: String?, releasedBy: [Code]) { self.status = status; self.since = since; self.releasedBy = releasedBy }
}

/// #114 A6: a report the athlete started and did not send (left by ‹, the app closed, the urgent route shown). The host keeps it durably per
/// `key` (C's, e.g. the session id and day) and returns it unchanged; it never sends, reads or reinterprets `payload` (C's own draft
/// encoding). Erased with the account. C discards it only when the report is kept (`WriteOutcome.kept`), when a review that carries no report
/// (the clinical route's sign answers) is answered `ok`, or when the athlete discards it: never on leaving, never because a hold stands.
/// Saving is never refused because of a hold.
public struct ReportDraft: Codable, Equatable, Sendable {
    public static let maxKeyLength = 128, maxPayloadBytes = 65_536, maxDrafts = 32
    public let key: String
    public let savedAt: Date
    public let payload: Data
    public init(key: String, savedAt: Date, payload: Data) { self.key = key; self.savedAt = savedAt; self.payload = payload }
}

/// The ports' answer when an implementation predates CCP-ONB-2.
public extension BoundaryError { static var notSupported: BoundaryError { BoundaryError(code: "NOT_SUPPORTED") } }

/// CCP-ONB-2 ports, as requirements of the existing protocols with defaults (NOT_SUPPORTED: no implementation guesses a retention, a window
/// or a draft). Front A's host implements all of them.
public extension CoachingReading {
    func raceWindow(kind: String, startDate: String) async -> Result<RaceWindow, BoundaryError> { .failure(.notSupported) }
    func onboardingRetention() async -> Result<OnboardingRetention?, BoundaryError> { .failure(.notSupported) }
    func reportDrafts() async -> Result<[ReportDraft], BoundaryError> { .failure(.notSupported) }
}
public extension CoachingWriting {
    /// `.success` only when the draft is on disk.
    func saveReportDraft(_ draft: ReportDraft) async -> Result<Void, BoundaryError> { .failure(.notSupported) }
    /// `.success` only when no draft with `key` is left on disk.
    func discardReportDraft(key: String) async -> Result<Void, BoundaryError> { .failure(.notSupported) }
}
