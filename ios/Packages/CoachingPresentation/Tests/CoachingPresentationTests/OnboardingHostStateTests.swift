import XCTest
@testable import CoachingPresentation

/// CCP-ONB-2 (#125) contract tests: the race window decodes the facade's answer (computed by the frozen intake reader, never by Swift), the
/// retention and draft types keep their shape, and the new ports exist as requirements with NOT_SUPPORTED defaults (an implementation from
/// before the change answers that, never a value). Host behaviour: CoachingHost OnboardingHostStateTests.
final class OnboardingHostStateTests: XCTestCase {
    #if os(macOS)
    func testRaceWindowDecodesTheFacadeAnswer() throws {
        let script = "const m=await import(process.argv[1]);console.log(JSON.stringify(['10K','MARATHON','ULTRA'].map(k=>m.raceWindow({kind:k,startDate:'2026-11-16'}))));"
        let (status, out) = try node(["--input-type=module", "-e", script, Repo.facade.appendingPathComponent("app-projections.mjs").path])
        XCTAssertEqual(status, 0, out)
        let w = try JSONDecoder().decode([RaceWindow].self, from: Data(try XCTUnwrap(out.split(separator: "\n").last).utf8))
        XCTAssertEqual(w[0].planWeeks, [4, 8, 12, 16]); XCTAssertTrue(w[0].limited)
        XCTAssertEqual(w[0].earliestDate, "2026-11-23"); XCTAssertEqual(w[0].latestDate, "2027-03-07")
        XCTAssertEqual(w[0].byWeeks.map(\.maxDays), [27, 55, 83, 111], "one day short of each plan's weeks: the engine's own refusal")
        XCTAssertFalse(w[1].limited); XCTAssertNil(w[1].latestDate); XCTAssertFalse(w[2].supported)
    }
    #endif

    func testRetentionAndDraftShapes() throws {
        let r = try JSONDecoder().decode(OnboardingRetention.self, from: Data(#"{"status":"CLINICAL_HUMAN_REQUIRED","since":"2026-11-17","releasedBy":["ACCOUNT_ERASURE"]}"#.utf8))
        XCTAssertEqual(r, OnboardingRetention(status: "CLINICAL_HUMAN_REQUIRED", since: "2026-11-17", releasedBy: ["ACCOUNT_ERASURE"]))
        let d = ReportDraft(key: "run:w0-run-d1:2026-11-17", savedAt: Date(timeIntervalSince1970: 1_795_000_000), payload: Data("{\"a\":1}".utf8))
        XCTAssertEqual(try JSONDecoder().decode(ReportDraft.self, from: JSONEncoder().encode(d)), d, "the payload comes back byte for byte")
        XCTAssertEqual([ReportDraft.maxKeyLength, ReportDraft.maxPayloadBytes, ReportDraft.maxDrafts], [128, 65_536, 32])
        XCTAssertEqual(CoachingContract.version, "RM-ABC-CONTRACT-3"); XCTAssertEqual(CoachingContract.projections, "RM-APP-PROJECTIONS-3")
    }

    /// A port implementation written before CCP-ONB-2 answers NOT_SUPPORTED, never a retention, a window or a draft.
    func testDefaultsAnswerNotSupported() async throws {
        final class Old: CoachingWriting, @unchecked Sendable {
            func onboard(_ answers: OnboardingAnswers, consents: Consents) async -> WriteOutcome { fatalError() }
            func restart(_ answers: OnboardingAnswers) async -> WriteOutcome { fatalError() }
            func submit(_ review: ReviewRequest) async -> WriteOutcome { fatalError() }
            func accept(decisionId: String) async -> WriteOutcome { fatalError() }
            func decline(decisionId: String) async -> WriteOutcome { fatalError() }
            func setHeartRateProfile(_ profile: HeartRateProfileRequest) async -> Result<HeartRateProfileAnswer, BoundaryError> { fatalError() }
            func eraseHeartRateProfile() async -> Result<HeartRateProfileAnswer, BoundaryError> { fatalError() }
            func setConsent(_ purpose: ConsentPurpose, granted: Bool) async -> WriteOutcome { fatalError() }
            func eraseHealthFacts(eventIds: [String]) async -> WriteOutcome { fatalError() }
            func eraseAccount() async -> WriteOutcome { fatalError() }
            func acknowledgeRecordLoss() async -> WriteOutcome { fatalError() }
        }
        let w: any CoachingWriting = Old()
        guard case .failure(let e) = await w.saveReportDraft(ReportDraft(key: "k", savedAt: Date(), payload: Data())) else { return XCTFail("default saved") }
        XCTAssertEqual(e.code, "NOT_SUPPORTED")
        guard case .failure = await w.discardReportDraft(key: "k") else { return XCTFail("default discarded") }
    }
}
