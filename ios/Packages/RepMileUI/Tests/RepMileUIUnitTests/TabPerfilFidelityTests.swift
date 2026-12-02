import CoachingPresentation
import Foundation
import XCTest
@testable import RepMileUI

/// #163 I17 (load error `577:2074` under the tab bar), B5 (consent state on `842:1948`) and the fail-closed gate they rely on.
@MainActor
final class TabPerfilFidelityTests: XCTestCase {
    private func loaded(_ scenario: Scenario, now: Date = Date(timeIntervalSince1970: 0)) async -> AppModel {
        let m = AppModel(reader: FixtureCoachingReader(scenario: scenario, store: Repo.store), writer: FixtureCoachingWriter(store: Repo.store),
                         health: FixtureHealthIngestStatus(queued: 0), athleteName: "Teste", now: { now })
        await m.load()
        return m
    }

    // MARK: I17

    /// The stale-version capture (`22-error-stale-version`): the tabs open on the error, nothing may start (no plan read: a hold cannot be
    /// ruled out), the saved weeks are offered, and no last update is claimed (this run never read the record in full).
    func testStaleVersionOpensTheTabsFailClosed() async {
        let m = await loaded(.staleVersion)
        XCTAssertEqual(m.route, .operationalError(code: "CONFLICT_STALE_VERSION"))
        XCTAssertTrue(m.route.opensTabs)
        XCTAssertNil(m.plan)
        XCTAssertEqual(m.unplannedRunGate, .recordUnavailable, "nil ≠ false: no plan read, no unplanned run")
        XCTAssertEqual(m.runSafetyGate(for: nil), .recordUnavailable, "a run in progress shows no prescribed step without a plan read")
        XCTAssertTrue(m.planUnverified, "QRE #183 P1: Plano and the session detail show no week, prescription or start")
        XCTAssertTrue(m.weeksRead, "the record still reads its weeks")
        XCTAssertNil(m.lastReadAt)
        let c = LoadErrorContent.of(code: "CONFLICT_STALE_VERSION", weeksRead: m.weeksRead, lastReadAt: m.lastReadAt)
        XCTAssertEqual(c.body, L.t("state.stale.body"))
        XCTAssertTrue(c.savedClaim)
        XCTAssertNil(c.lastUpdate)
        XCTAssertEqual(RunSessionScreen.gateTitle(.recordUnavailable), L.t("state.opError.title"), "QRE #183 P2: not a safety pause")
        XCTAssertNotEqual(RunSessionScreen.gateTitle(.recordUnavailable), L.t("state.blocked.title"))
    }

    func testOtherRoutesDoNotOpenTheTabsOnAnError() {
        XCTAssertTrue(RootRoute.app.opensTabs)
        for r in [RootRoute.loading, .onboarding, .accountErased, .integrityFailure, .recordLost, .unrecognized("X")] {
            XCTAssertFalse(r.opensTabs, "\(r)")
        }
    }

    func testAFullReadStampsTheLastUpdateAndOffersNoSavedPlanOutsideAnError() async {
        let at = Date(timeIntervalSince1970: 1_700_000_000)
        let m = await loaded(.today, now: at)
        XCTAssertEqual(m.route, .app)
        XCTAssertEqual(m.lastReadAt, at)
        XCTAssertFalse(m.planUnverified)
        XCTAssertNil(m.unplannedRunGate, "an ordinary day still lets an unplanned run start")
        await m.accountErased()
        XCTAssertNil(m.lastReadAt, "nothing of the erased record stays")
    }

    func testLoadErrorContentMapping() {
        let at = Date(timeIntervalSince1970: 1_700_000_000), utc = TimeZone(identifier: "UTC")!
        let generic = LoadErrorContent.of(code: "OPERATIONAL_ERROR", weeksRead: false, lastReadAt: at, timeZone: utc)
        XCTAssertEqual(generic.body, L.t("loadError.cause"), "QRE #183 P2: nothing is claimed saved when no week was read")
        XCTAssertFalse(generic.savedClaim)
        let read = LoadErrorContent.of(code: "OPERATIONAL_ERROR", weeksRead: true, lastReadAt: nil)
        XCTAssertEqual(read.body, L.t("loadError.body"))
        XCTAssertTrue(read.savedClaim)
        XCTAssertEqual(generic.lastUpdate, L.f("loadError.lastUpdate", Fmt.weekdayAndTime(at, in: utc)))
        XCTAssertFalse(Fmt.weekdayAndTime(at, in: utc).contains("-feira"))
        for key in ["loadError.lead", "loadError.rest", "loadError.body", "loadError.noData", "loadError.cause", "loadError.lastUpdate"] {
            XCTAssertNotEqual(L.t(key), key, key)
        }
    }

    // MARK: B5

    /// Nothing is drawn as on or off before the engine recorded a write on this screen; then exactly the recorded state; a refused write
    /// changes nothing.
    func testConsentStateIsOnlyWhatTheEngineRecorded() async {
        let ok = ProfileViewModel(writer: PrivacyWriter(), reload: {}, eraseRecordings: {}, accountErased: {})
        for p in ConsentPurpose.allCases { XCTAssertEqual(ok.consentState(p), .unknown, p.rawValue) }
        await ok.setConsent(.learning, granted: false)
        XCTAssertEqual(ok.consentState(.learning), .revoked)
        XCTAssertEqual(ok.consentState(.healthSignals), .unknown, "one purpose's write says nothing of another")
        await ok.setConsent(.learning, granted: true)
        XCTAssertEqual(ok.consentState(.learning), .granted)

        let refused = ProfileViewModel(writer: PrivacyWriter(consentAnswer: FixtureCoachingWriter.unavailable), reload: {}, eraseRecordings: {},
                                       accountErased: {})
        await refused.setConsent(.healthSignals, granted: false)
        XCTAssertEqual(refused.consentState(.healthSignals), .unknown, "a revocation the engine did not record is not shown as off")
        XCTAssertEqual(refused.consentFailed, [.healthSignals])
    }

    func testPerfilCopyHasNoDeveloperTextAndIsTranslated() {
        for lang in ["pt-BR", "en", "es"] {
            guard let path = L.bundle.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: lang),
                  let d = NSDictionary(contentsOfFile: path) as? [String: String] else { return XCTFail(lang) }
            XCTAssertFalse(d.values.contains { $0.contains("quando houver na V1") || $0.contains("when V1 has") || $0.contains("cuando la V1") }, lang)
            for key in ["profile.section.you", "profile.paces", "profile.dataPrivacy", "privacy.title", "privacy.consents", "privacy.consent.COACHING.detail",
                        "privacy.consent.HEALTH_SIGNALS.detail", "privacy.consent.LEARNING.detail", "privacy.eraseHealth", "privacy.eraseAccount"] {
                XCTAssertNotNil(d[key], "\(lang) \(key)")
            }
        }
        XCTAssertFalse(ProfileScreen.languageName("pt-BR").isEmpty)
    }

    /// QRE #183 P3: the ring is the plan's run/strength division of planned minutes; even when either is missing.
    func testAvatarRingFollowsThePlannedDivision() async {
        let m = await loaded(.today)
        let sessions = m.plan?.week?.sessions ?? []
        let share = ProfileAvatar.runShare(sessions)
        XCTAssertGreaterThan(share, 0); XCTAssertLessThan(share, 1)
        XCTAssertEqual(ProfileAvatar.runShare([]), 0.5)
        XCTAssertEqual(ProfileAvatar.runShare(sessions.filter { $0.sport.raw == "RUN" }), 0.5, "no strength minutes: no division claimed")
    }
}
