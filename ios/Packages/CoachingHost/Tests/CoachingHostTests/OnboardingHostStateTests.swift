import Foundation
import XCTest
@testable @_spi(CoachingHostTesting) import CoachingHost
import CoachingPresentation

/// CCP-ONB-2 (#125) through THIS host (JSContext over the production bundle, the native store, the test Keychain storage): D24 clinical
/// retention, D04 race window, #114 A6 report drafts. Every engine answer here is the real engine's (the bundle), so each test is also the
/// engine replay of its case; CHRESULT lines are the evidence the run log keeps.
final class OnboardingHostStateTests: XCTestCase {
    static func clinical(_ a: OnboardingAnswers) -> OnboardingAnswers { var x = a; x.athlete.eligibility.persistentPain = true; return x }

    // MARK: D24

    func testClinicalOnboardingIsRetainedAcrossRelaunchUntilAccountErasure() async throws {
        let f = try await HostFixture.make("d24"); defer { TestEnv.cleanup("d24") }
        let none = try await f.host.onboardingRetention().get(); XCTAssertNil(none)
        let first = await f.host.onboard(Self.clinical(Athlete.answers()), consents: Athlete.all).answer
        XCTAssertEqual(first.planOutcome, .clinicalHumanRequired); XCTAssertEqual(first.enrolled, false)
        let r = try await f.host.onboardingRetention().get()
        XCTAssertEqual(r?.status, "CLINICAL_HUMAN_REQUIRED"); XCTAssertEqual(r?.releasedBy, ["ACCOUNT_ERASURE"]); XCTAssertNotNil(r?.since)
        guard case .failure(let e) = await f.host.plan(week: nil) else { return XCTFail("no enrolment is invented") }
        XCTAssertEqual(e.code, "NOT_ENROLLED")
        // SSCTR C4 / Figma 838:3756: the same draft, and a changed one, are never sent while the retention stands.
        for a in [Self.clinical(Athlete.answers()), Athlete.answers()] {
            let again = await f.host.onboard(a, consents: Athlete.all).answer
            XCTAssertEqual(again.error?.code, "CLINICAL_RETENTION"); XCTAssertEqual(again.state, .blocked)
        }
        guard case .failure(let e2) = await f.host.plan(week: nil) else { return XCTFail("the unchanged draft without the flag enrolled") }
        XCTAssertEqual(e2.code, "NOT_ENROLLED", "nothing reached the engine")
        // Relaunch: the retention is on disk.
        let g = try await f.reopen()
        let after = try await g.host.onboardingRetention().get(); XCTAssertEqual(after, r)
        let third = await g.host.onboard(Athlete.answers(), consents: Athlete.all).answer; XCTAssertEqual(third.error?.code, "CLINICAL_RETENTION")
        // Account erasure releases it (the side file goes with the account).
        let erased = await g.host.eraseAccount()
        XCTAssertEqual(erased.answer.error?.code, "NOT_ENROLLED", "no record exists; the native side is erased anyway (QRE-A-06)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: CoachingHost.signalsFile(TestEnv.rootNoClean("d24"), g.host.tag).path))
        let gone = try await g.host.onboardingRetention().get(); XCTAssertNil(gone)
        emit("ccp-onb-2-d24", ["first": "CLINICAL_HUMAN_REQUIRED/enrolled=false", "resend": "CLINICAL_RETENTION (nothing sent)", "afterRelaunch": "retained", "afterErasure": "signals file removed"])
    }

    /// QRE P2-1: the in-flight marker is on disk before the onboarding is sent; a lost retention write or a process death never lets a
    /// changed draft enrol afterwards.
    func testTheRetentionSurvivesAFailedWriteAndAProcessDeath() async throws {
        // (a) The marker cannot be written: nothing is sent.
        let e = try await HostFixture.make("d24-nomark"); defer { TestEnv.cleanup("d24-nomark") }
        e.host.signals.writeHook = { false }
        let none = await e.host.onboard(Self.clinical(Athlete.answers()), consents: Athlete.all).answer
        XCTAssertEqual(none.error?.code, "PERSISTENCE_FAILURE"); e.host.signals.writeHook = nil
        guard case .failure(let ne) = await e.host.plan(week: nil) else { return XCTFail("enrolled") }; XCTAssertEqual(ne.code, "NOT_ENROLLED")
        // QRE re-check P2: the marker of an onboarding that was never sent is not replayed later (writes work again): no retention, and a
        // fresh onboarding enrols.
        let noneAfter = try await e.host.onboardingRetention().get(); XCTAssertNil(noneAfter, "a marker for nothing sent was replayed")
        XCTAssertFalse(e.host.signals.current.onboardingInFlight)
        let fresh = await e.host.onboard(Athlete.answers(), consents: Athlete.all).answer.planOutcome; XCTAssertEqual(fresh, .planCreated)
        // (b) The marker is on disk, the engine answers CLINICAL, the retention write fails, the app is killed: the next process holds it.
        let f = try await HostFixture.make("d24-durable"); defer { TestEnv.cleanup("d24-durable") }
        var n = 0; f.host.signals.writeHook = { n += 1; return n == 1 }
        let o = await f.host.onboard(Self.clinical(Athlete.answers()), consents: Athlete.all).answer
        XCTAssertEqual(o.error?.code, "PERSISTENCE_FAILURE", "never reported as saved")
        let g = try await f.reopen()
        let r = try await g.host.onboardingRetention().get(); XCTAssertEqual(r?.status, "ONBOARDING_UNCONFIRMED"); XCTAssertNil(r?.since)
        let changed = await g.host.onboard(Athlete.answers(), consents: Athlete.all).answer; XCTAssertEqual(changed.error?.code, "CLINICAL_RETENTION")
        guard case .failure(let ge) = await g.host.plan(week: nil) else { return XCTFail("a changed draft enrolled") }; XCTAssertEqual(ge.code, "NOT_ENROLLED")
        // (c) Killed right after the marker, before any answer: the same.
        let h = try await HostFixture.make("d24-killed"); defer { TestEnv.cleanup("d24-killed") }
        _ = await h.host.onQueue { h.host.signals.update { $0.onboardingInFlight = true } }
        let k = try await h.reopen()
        let kr = try await k.host.onboardingRetention().get(); XCTAssertEqual(kr?.status, "ONBOARDING_UNCONFIRMED")
        let ko = await k.host.onboard(Athlete.answers(), consents: Athlete.all).answer; XCTAssertEqual(ko.error?.code, "CLINICAL_RETENTION")
        // (d) A marker left beside a record (the enrolment happened, then the process died): cleared on open, never a retention.
        let m = try await HostFixture.make("d24-enrolled"); defer { TestEnv.cleanup("d24-enrolled") }
        _ = await m.host.onboard(Athlete.answers(), consents: Athlete.all)
        _ = await m.host.onQueue { m.host.signals.update { $0.onboardingInFlight = true } }
        let mm = try await m.reopen()
        let mr = try await mm.host.onboardingRetention().get(); XCTAssertNil(mr); XCTAssertFalse(mm.host.signals.current.onboardingInFlight)
        emit("ccp-onb-2-d24-durability", ["markerNotWritten": "nothing sent", "retentionWriteFailed": "PERSISTENCE_FAILURE; next process: ONBOARDING_UNCONFIRMED, changed draft refused",
                                          "killedAfterMarker": "ONBOARDING_UNCONFIRMED, refused", "markerWithRecord": "cleared"])
    }

    func testAnUnreadableSignalsFileSendsNothing() async throws {
        let f = try await HostFixture.make("d24-unreadable"); defer { TestEnv.cleanup("d24-unreadable") }
        try Data("not json".utf8).write(to: CoachingHost.signalsFile(TestEnv.rootNoClean("d24-unreadable"), f.host.tag))
        let g = try await f.reopen()
        let o = await g.host.onboard(Athlete.answers(), consents: Athlete.all).answer
        XCTAssertFalse(o.ok); XCTAssertNotEqual(o.planOutcome, .planCreated)
        guard case .failure = await g.host.onboardingRetention() else { return XCTFail("an unreadable file is never read as 'no retention'") }
    }

    // MARK: D04

    func testRaceWindowIsTheEnginesAndItsBoundsAreTheEnginesBounds() async throws {
        let f = try await HostFixture.make("d04"); defer { TestEnv.cleanup("d04") }
        let w = try await f.host.raceWindow(kind: "10K", startDate: "2026-11-16").get()
        XCTAssertTrue(w.supported); XCTAssertTrue(w.limited); XCTAssertEqual(w.planWeeks, [4, 8, 12, 16])
        XCTAssertEqual(w.minDays, 7); XCTAssertEqual(w.maxDays, 111); XCTAssertEqual(w.earliestDate, "2026-11-23"); XCTAssertEqual(w.latestDate, "2027-03-07")
        let m = try await f.host.raceWindow(kind: "MARATHON", startDate: "2026-11-16").get(); XCTAssertFalse(m.limited, "the marathon outside the window is the preparatory plan")
        let u = try await f.host.raceWindow(kind: "ULTRA", startDate: "2026-11-16").get(); XCTAssertFalse(u.supported)
        // The bounds through the engine itself: the last accepted day enrols, the next one is refused.
        for (day, want) in [(w.latestDate!, true), ("2027-03-08", false), ("2026-11-22", false)] {
            let h = try await HostFixture.make("d04-\(day)"); defer { TestEnv.cleanup("d04-\(day)") }
            var a = Athlete.answers(); a.weeks = 16; a.athlete.goals.run = RunGoal(kind: "RACE", event: GoalEvent(kind: "10K", date: day))
            let o = await h.host.onboard(a, consents: Athlete.all).answer.planOutcome
            XCTAssertEqual(o == .planCreated, want, "\(day): \(o)")
        }
        emit("ccp-onb-2-d04", ["10K": "\(w.minDays!)..\(w.maxDays!) days, weeks \(w.planWeeks)", "latestEnrols": "yes", "dayAfterAndDayBefore": "refused by the engine"])
    }

    // MARK: #114 A6

    /// SSCTR (PR #137): saving or recovering a draft never changes the plan: its state and the hold's level, as the engine's view gives them.
    func planState(_ h: CoachingHost) async throws -> String {
        let p = try await h.plan(week: nil).get(); return "\(p.state)/\(p.hold?.guidance.level.raw ?? "no-hold")"
    }

    func testReportDraftSurvivesTheClinicalRouteTheUrgentCaseAndARelaunch() async throws {
        let f = try await HostFixture.make("a6"); defer { TestEnv.cleanup("a6") }
        _ = await f.host.onboard(Athlete.answers(), consents: Athlete.all)
        let enc = JSONEncoder(); enc.outputFormatting = .sortedKeys
        // 1. The report with a stop for a symptom, kept as a draft first, then sent: the engine KEEPS its facts and opens the clinical route
        //    (warning signs REQUIRED). Kept → C discards that draft (the facts are in the record, not lost).
        let stop = AthleteObservation.plannedRun(sessionId: "w0-run-d1", occurrenceDate: "2026-11-17", observedAt: "2026-11-17T07:20:00-03:00",
                                                 actual: PlannedRunActual(completed: false, minutes: 12, rpe: 7, stop: RunStop(reason: .symptom)), response: .unknown)
        let report = ReviewRequest(.sessionReports([stop]), eligibility: Athlete.screen("2026-11-17"))
        f.clock.set(day: "2026-11-17", "19:00")
        let p0 = try await planState(f.host)
        _ = try await f.host.saveReportDraft(ReportDraft(key: "run:w0-run-d1:2026-11-17", savedAt: Date(timeIntervalSince1970: 1_795_000_000), payload: try enc.encode(report))).get()
        let p0b = try await planState(f.host); XCTAssertEqual(p0b, p0, "saving a draft changes nothing")
        let route = await f.host.submit(report)
        XCTAssertEqual(route.answer.warningSignScreen?.status, "REQUIRED"); XCTAssertFalse(route.kept.isEmpty, "the report's facts are kept")
        _ = try await f.host.discardReportDraft(key: "run:w0-run-d1:2026-11-17").get()
        // 2. The route's sign answers, in progress, with an URGENT sign already answered yes: kept as a draft; the athlete leaves by ‹ (nothing is
        //    called), the app is killed and relaunched: the draft comes back byte for byte, nothing was sent, the plan is not held yet.
        let s = try await f.host.warningSignSet(condition: "MINOR_DISCOMFORT").get()
        var urgent = try WellbeingDeclaration(condition: .minorDiscomfort, set: s, intent: .reduceLight, days: 2)
        for x in urgent.warningSigns.asked { try urgent.warningSigns.answer(x, x == "chestPainPressureOrTightness") }
        let routeReview = ReviewRequest(.notFeeling100(urgent, reports: []), eligibility: Athlete.screen("2026-11-17"))
        let key = "route:w0-run-d1:2026-11-17", payload = try enc.encode(routeReview)
        let p1 = try await planState(f.host)
        _ = try await f.host.saveReportDraft(ReportDraft(key: key, savedAt: Date(timeIntervalSince1970: 1_795_000_100), payload: payload)).get()
        let p1b = try await planState(f.host); XCTAssertEqual(p1b, p1, "a draft with an urgent sign is not a hold")
        let g = try await f.reopen()
        let p1c = try await planState(g.host); XCTAssertEqual(p1c, p1, "nor after the relaunch")
        XCTAssertFalse(p1c.contains("blocked") || p1c.contains("URGENT"), "no hold before the route's answers are sent: \(p1c)")
        let back = try await g.host.reportDrafts().get()
        XCTAssertEqual(back.map(\.key), [key]); XCTAssertEqual(back.first?.payload, payload, "no silent loss")
        // 3. Sent after the relaunch: the urgent hold (BLOCKED, URGENT_CARE_ADVISED). Answer ok → C discards the route draft.
        let held = await g.host.submit(routeReview)
        XCTAssertEqual(held.answer.status, "CLINICAL_HUMAN_REQUIRED")
        let plan = try await g.host.plan(week: nil).get(); XCTAssertEqual(plan.state, .blocked); XCTAssertEqual(plan.hold?.guidance.level, "URGENT_CARE_ADVISED")
        _ = try await g.host.discardReportDraft(key: key).get()
        // 4. While the urgent hold stands, a new report draft is still kept (saving is never blocked by a hold) and survives a relaunch.
        let loose = AthleteObservation.unplannedRun(occurrenceDate: "2026-11-18", observedAt: "2026-11-18T18:00:00-03:00", actual: UnplannedRunActual(completed: true, minutes: 20, rpe: 3), response: .unknown)
        let later = try enc.encode(ReviewRequest(.sessionReports([loose]), eligibility: nil))
        let p2 = try await planState(g.host)
        _ = try await g.host.saveReportDraft(ReportDraft(key: "unplanned:2026-11-18", savedAt: Date(timeIntervalSince1970: 1_795_090_000), payload: later)).get()
        let p2b = try await planState(g.host); XCTAssertEqual(p2b, p2, "the hold stands, unchanged")
        let h = try await g.reopen()
        let p2c = try await planState(h.host); XCTAssertEqual(p2c, p2, "the hold stands after the relaunch")
        let underHold = try await h.host.reportDrafts().get(); XCTAssertEqual(underHold.map(\.payload), [later])
        // 5. The account erasure takes the drafts file.
        let file = CoachingHost.draftsFile(TestEnv.rootNoClean("a6"), h.host.tag)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))
        let erased = await h.host.eraseAccount(); XCTAssertTrue(erased.answer.ok)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        emit("ccp-onb-2-a6", ["report": "kept by the engine, route REQUIRED, draft discarded", "routeDraftWithUrgentSign": "left by ‹, relaunched, byte-identical",
                              "sent": "BLOCKED URGENT_CARE_ADVISED", "draftUnderHold": "saved, survives relaunch", "afterErasure": "drafts file removed"])
    }

    func testDraftLimitsAndAnUnreadableFileLoseNothing() async throws {
        let f = try await HostFixture.make("a6-limits"); defer { TestEnv.cleanup("a6-limits") }
        for i in 0..<ReportDraft.maxDrafts { _ = try await f.host.saveReportDraft(ReportDraft(key: "k\(i)", savedAt: Date(), payload: Data([UInt8(i)]))).get() }
        guard case .failure(let full) = await f.host.saveReportDraft(ReportDraft(key: "one-more", savedAt: Date(), payload: Data())) else { return XCTFail("33rd draft") }
        XCTAssertEqual(full.code, "LIMIT_EXCEEDED")
        _ = try await f.host.saveReportDraft(ReportDraft(key: "k0", savedAt: Date(), payload: Data("replaced".utf8))).get()   // a key is replaced, not added
        let all = try await f.host.reportDrafts().get(); XCTAssertEqual(all.count, ReportDraft.maxDrafts); XCTAssertEqual(all.first { $0.key == "k0" }?.payload, Data("replaced".utf8))
        guard case .failure = await f.host.saveReportDraft(ReportDraft(key: "big", savedAt: Date(), payload: Data(count: ReportDraft.maxPayloadBytes + 1))) else { return XCTFail("too big") }
        guard case .failure = await f.host.saveReportDraft(ReportDraft(key: "", savedAt: Date(), payload: Data())) else { return XCTFail("empty key") }
        // A write that fails is reported, and the file keeps what it had.
        f.host.drafts.writeHook = { false }
        guard case .failure(let pf) = await f.host.saveReportDraft(ReportDraft(key: "k1", savedAt: Date(), payload: Data("lost?".utf8))) else { return XCTFail("write hook") }
        XCTAssertEqual(pf.code, "PERSISTENCE_FAILURE"); f.host.drafts.writeHook = nil
        let still = try await f.host.reportDrafts().get(); XCTAssertEqual(still.first { $0.key == "k1" }?.payload, Data([1]))
        // An unreadable file is never read as "no drafts" and never overwritten.
        let file = CoachingHost.draftsFile(TestEnv.rootNoClean("a6-limits"), f.host.tag)
        try Data("garbage".utf8).write(to: file)
        guard case .failure = await f.host.reportDrafts() else { return XCTFail("unreadable read as empty") }
        guard case .failure = await f.host.saveReportDraft(ReportDraft(key: "new", savedAt: Date(), payload: Data())) else { return XCTFail("overwrote") }
        XCTAssertEqual(try Data(contentsOf: file), Data("garbage".utf8))
    }

    // MARK: SEC (#125): the health-facts erasure takes every report draft (their payload may hold sign answers; it is opaque to the host)

    /// Health facts on record (a "não estou 100%" declaration with a sign answered yes): their event ids, as the history lists them.
    func healthFacts(_ f: HostFixture) async -> [String] {
        f.clock.set(day: "2026-11-17", "19:00")
        guard let set = try? await f.host.warningSignSet(condition: "MINOR_DISCOMFORT").get(),
              var w = try? WellbeingDeclaration(condition: .minorDiscomfort, set: set, intent: .reduceLight, days: 2) else { return [] }
        for x in w.warningSigns.asked { try? w.warningSigns.answer(x, x == "swelling") }
        _ = await f.host.submit(ReviewRequest(.notFeeling100(w, reports: []), eligibility: Athlete.screen("2026-11-17")))
        return ((try? await f.host.history().get())?.facts ?? []).map(\.eventId)
    }

    func testEraseHealthFactsErasesEveryReportDraft() async throws {
        let f = try await HostFixture.make("a6-erase"); defer { TestEnv.cleanup("a6-erase") }
        _ = await f.host.onboard(Athlete.answers(), consents: Athlete.all)
        let ids = await healthFacts(f); XCTAssertFalse(ids.isEmpty)
        for k in ["route:w0-run-d1:2026-11-17", "unplanned:2026-11-18"] { _ = try await f.host.saveReportDraft(ReportDraft(key: k, savedAt: Date(), payload: Data("signs".utf8))).get() }
        let file = CoachingHost.draftsFile(TestEnv.rootNoClean("a6-erase"), f.host.tag)
        // A temporary an earlier writer left behind (it holds the same drafts) goes too.
        let tmp = file.deletingLastPathComponent().appendingPathComponent(".\(file.lastPathComponent).1.X.tmp"); try Data("signs".utf8).write(to: tmp)
        let erased = await f.host.eraseHealthFacts(eventIds: ids); XCTAssertTrue(erased.answer.ok, "\(erased.answer)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path)); XCTAssertFalse(FileManager.default.fileExists(atPath: tmp.path), "orphan temporary removed")
        XCTAssertFalse(f.host.signals.current.draftsErasurePending, "released once the file is gone")
        let none = try await f.host.reportDrafts().get(); XCTAssertEqual(none, [])
        let g = try await f.reopen(); let after = try await g.host.reportDrafts().get(); XCTAssertEqual(after, [])
        emit("ccp-onb-2-erase-health-facts", ["drafts": "2 removed with the health facts", "marker": "released", "afterRelaunch": "none"])
    }

    /// QRE P3-5: the engine refuses the erasure (unknown ids); the drafts are gone anyway (the athlete's act; privacy first).
    func testARefusedErasureStillTakesTheDrafts() async throws {
        let f = try await HostFixture.make("a6-erase-refused"); defer { TestEnv.cleanup("a6-erase-refused") }
        _ = await f.host.onboard(Athlete.answers(), consents: Athlete.all)
        _ = try await f.host.saveReportDraft(ReportDraft(key: "route:x", savedAt: Date(), payload: Data("signs".utf8))).get()
        let refused = await f.host.eraseHealthFacts(eventIds: ["no-such-event"])
        XCTAssertEqual(refused.answer.error?.code, "NOT_FOUND")
        let none = try await f.host.reportDrafts().get(); XCTAssertEqual(none, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: CoachingHost.draftsFile(TestEnv.rootNoClean("a6-erase-refused"), f.host.tag).path))
    }

    func testAFailureBetweenTheErasureStepsNeverLeavesADraftReadable() async throws {
        let f = try await HostFixture.make("a6-erase-fail"); defer { TestEnv.cleanup("a6-erase-fail") }
        _ = await f.host.onboard(Athlete.answers(), consents: Athlete.all)
        let ids = await healthFacts(f)
        _ = try await f.host.saveReportDraft(ReportDraft(key: "route:w0-run-d1:2026-11-17", savedAt: Date(), payload: Data("chest pain: yes".utf8))).get()
        let file = CoachingHost.draftsFile(TestEnv.rootNoClean("a6-erase-fail"), f.host.tag)
        // The removal fails after the marker is on disk: the marker stays, and no draft is read or written while it does.
        f.host.drafts.removeHook = { false }
        _ = await f.host.eraseHealthFacts(eventIds: ids)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path)); XCTAssertTrue(f.host.signals.current.draftsErasurePending)
        guard case .failure = await f.host.reportDrafts() else { return XCTFail("a draft the erasure asked to remove was read") }
        guard case .failure = await f.host.saveReportDraft(ReportDraft(key: "new", savedAt: Date(), payload: Data())) else { return XCTFail("written over a pending erasure") }
        // The next process completes it when it opens, before anything else: checked BEFORE any read (a planted temporary goes too).
        let tmp = file.deletingLastPathComponent().appendingPathComponent(".\(file.lastPathComponent).1.X.tmp"); try Data("signs".utf8).write(to: tmp)
        let g = try await f.reopen()
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path), "completed on open"); XCTAssertFalse(FileManager.default.fileExists(atPath: tmp.path))
        XCTAssertFalse(g.host.signals.current.draftsErasurePending, "released on open")
        let after = try await g.host.reportDrafts().get(); XCTAssertEqual(after, [])
        // A process that died right after writing the marker (nothing removed yet) is completed the same way.
        _ = try await g.host.saveReportDraft(ReportDraft(key: "again", savedAt: Date(), payload: Data("x".utf8))).get()
        _ = await g.host.onQueue { g.host.signals.update { $0.draftsErasurePending = true } }
        let h = try await g.reopen(); let gone = try await h.host.reportDrafts().get(); XCTAssertEqual(gone, [])
        emit("ccp-onb-2-erase-health-facts-failure", ["removalFailed": "marker kept, drafts unreadable and unwritable", "nextProcess": "completed, marker released",
                                                      "deathAfterMarker": "completed on the next read"])
    }
}
