import CoachingPresentation
import SwiftUI
import XCTest
@testable import RepMileUI

/// #99: Hoje under a clinical hold (Figma 72 `805:492` urgent, `805:410` professional), the held week marks, the neutral light, the tab bar's
/// inset (`880:4403`) and the large-text scale of the week strip (`889:515`). Replays the real engine's captures (`plan-blocked-urgent`,
/// `17-plan-blocked`, `13-plan-w1`).
@MainActor
final class HoldTodayTests: XCTestCase {
    override func setUp() async throws { HoldAcknowledgement.reset() }
    private func plan(_ name: String) throws -> PlanView { try Repo.store.decode(PlanView.self, name, at: "view") }
    private func today(_ p: PlanView, paused: Bool = false, gate: NotStartableReason = .blocked) -> TodayContent {
        TodayContent.build(plan: p, logged: nil, presentation: nil, weekPlan: nil, paused: paused, holdLayout: true) { _ in .notStartable(reason: gate) }
    }

    // MARK: headline and signal

    func testAnUrgentHoldHeadlinesTheUrgentInstruction() throws {
        let p = try plan("plan-blocked-urgent")
        XCTAssertEqual(p.clinicalGuidance, .urgentCare)
        let c = today(p)
        XCTAssertEqual(c.heroLead, "", "one tone: the instruction is the whole headline")
        XCTAssertEqual(c.heroRest, L.t("today.hero.urgent.interim"))
        XCTAssertTrue(c.paused)
        XCTAssertNil(c.next, "nothing starts")
        XCTAssertNotNil(c.signalAt)
        XCTAssertEqual(c.signalAt, Fmt.instant(try XCTUnwrap(p.hold?.since)))
    }

    func testAProfessionalHoldHeadlinesNoPrescription() throws {
        let c = today(try plan("17-plan-blocked"))
        XCTAssertEqual(c.heroLead, "")
        XCTAssertEqual(c.heroRest, L.t("today.hero.held"))
        XCTAssertNotNil(c.signalAt)
    }

    /// A host gate without a clinical hold (outside V1 scope) keeps its own headline and has no reported sign to date.
    func testAHostGateWithoutAHoldKeepsThePausedHeadline() throws {
        let c = today(try plan("13-plan-w1"), paused: true, gate: .outsideV1Scope)
        XCTAssertEqual(c.heroLead, L.t("today.hero.paused"))
        XCTAssertNil(c.signalAt)
        XCTAssertTrue(c.paused)
    }

    func testTheSignalTimeIsTheInstantOrNothing() {
        let utc = TimeZone(identifier: "UTC")!
        let s = Fmt.instant("2026-11-17T11:00:00.000Z", in: utc)
        XCTAssertNotNil(s)
        XCTAssertTrue(s?.contains("17") == true && s?.contains("11") == true && s?.contains(" · ") == true, s ?? "nil")
        XCTAssertNotNil(Fmt.instant("2026-11-17T11:00:00Z", in: utc), "without fractional seconds")
        XCTAssertNil(Fmt.instant("not a date"), "no made-up time")
    }

    // MARK: held marks and light

    func testUnderAHoldEveryOpenSessionIsHeldNeverPlannedOrNext() throws {
        for name in ["plan-blocked-urgent", "17-plan-blocked"] {
            let marks = today(try plan(name)).days.flatMap(\.marks)
            XCTAssertFalse(marks.isEmpty, name)
            XCTAssertTrue(marks.contains { $0.status == .held }, name)
            for m in marks { XCTAssertTrue([.held, .done, .missed].contains(m.status), "\(name) \(m.id) \(m.status)") }
        }
        let valid = today(try plan("13-plan-w1"), gate: .blocked)
        XCTAssertFalse(valid.days.flatMap(\.marks).contains { $0.status == .held }, "a valid plan holds nothing")
    }

    func testTheLightIsNeutralWhenNothingMayStart() throws {
        XCTAssertEqual(TodayView.glowColor(today(try plan("plan-blocked-urgent"))), RM.Palette.luzNeutra)
        XCTAssertEqual(TodayView.glowColor(today(try plan("17-plan-blocked"))), RM.Palette.luzNeutra)
        let valid = TodayContent.build(plan: try plan("13-plan-w1"), logged: nil, presentation: nil, weekPlan: nil) { _ in .startable }
        XCTAssertEqual(TodayView.glowColor(valid), RM.Palette.luzCorrida, "the long run is next: the run light")
    }

    /// #129: the #99 layout's keys are every `hold.*` key of the copy table plus the three `today.*` keys it shows, so a new `hold.*` key
    /// cannot ship without gating the layout (a pt-BR line leaking into EN/ES).
    func testTheLayoutKeysAreEveryHoldKeyOfTheCopyTable() throws {
        let psv = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Copy/copy.psv").standardized
        let keys = try String(contentsOf: psv, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }
            .compactMap { $0.split(separator: "|", omittingEmptySubsequences: false).first.map(String.init) }
        let expected = Set(keys.filter { $0.hasPrefix("hold.") }).union(["today.hero.urgent.interim", "today.hero.held", "today.signal"])
        XCTAssertEqual(Set(HoldPanel.copyKeys), expected)
        XCTAssertEqual(HoldPanel.copyKeys.count, expected.count, "no key listed twice")
    }

    // MARK: held sports and "Entendi"

    func testHeldSportsAreTheOnesTheEngineHolds() throws {
        XCTAssertEqual(HoldPanel.heldSports(try plan("plan-blocked-urgent")), [.run, .strength])
        XCTAssertEqual(HoldPanel.heldSports(try plan("13-plan-w1")), [], "nothing held in a valid plan")
        var view = try XCTUnwrap(try Repo.store.object("17-plan-blocked")["view"] as? [String: Any])
        view["sports"] = ["RUN": ["programmed": true, "state": "BLOCKED"], "STRENGTH": ["programmed": true, "state": "ACTIVE"]]
        let one = try JSONDecoder().decode(PlanView.self, from: JSONSerialization.data(withJSONObject: view))
        XCTAssertEqual(HoldPanel.heldSports(one), [.run])
        view["sports"] = [String: Any]()
        let none = try JSONDecoder().decode(PlanView.self, from: JSONSerialization.data(withJSONObject: view))
        XCTAssertEqual(HoldPanel.heldSports(none), [], "a sport the view does not name is not listed")
    }

    /// QRE P3: "Entendi" is re-read when the hold on screen changes (a new hold asks again; the earlier one stays acknowledged).
    func testEntendiIsReReadWhenTheHoldChanges() throws {
        let a = UrgentCareBanner.key(for: try plan("plan-blocked-urgent")), b = UrgentCareBanner.key(for: try plan("17-plan-blocked"))
        let state = HoldAcknowledgementState(key: a)
        XCTAssertFalse(state.acknowledged)
        state.acknowledge()
        XCTAssertTrue(state.acknowledged)
        state.show(b)
        XCTAssertFalse(state.acknowledged, "another hold asks again")
        state.show(a)
        XCTAssertTrue(state.acknowledged)
        XCTAssertTrue(HoldAcknowledgementState(key: a).acknowledged, "a new panel for the same hold reads it")
    }

    /// QRE P1: the #99 layout only where its copy is translated. EN/ES are pending, so Hoje keeps the #73 rendering there: the paused
    /// headline (translated), no signal micro.
    func testHojeKeepsTheTranslatedRenderingWhereTheHoldCopyIsPending() throws {
        XCTAssertTrue(HoldPanel.layoutAvailable(in: "pt-BR"))
        XCTAssertFalse(HoldPanel.layoutAvailable(in: "en"))
        XCTAssertFalse(HoldPanel.layoutAvailable(in: "es"))
        XCTAssertTrue(L.translated(["state.blocked.urgent.title.interim", "state.blocked.urgent.body.interim", "state.blocked.action"], in: "en"))
        XCTAssertTrue(L.translated(["state.blocked.urgent.title.interim", "state.blocked.urgent.body.interim", "state.blocked.action"], in: "es"))
        for name in ["plan-blocked-urgent", "17-plan-blocked"] {
            let c = TodayContent.build(plan: try plan(name), logged: nil, presentation: nil, weekPlan: nil, holdLayout: false) { _ in .notStartable(reason: .blocked) }
            XCTAssertEqual(c.heroLead, L.t("today.hero.paused"), name)
            XCTAssertNil(c.signalAt, name)
            XCTAssertNil(c.next, name)
        }
    }

    func testEntendiIsRememberedPerHoldOnly() throws {
        let a = UrgentCareBanner.key(for: try plan("plan-blocked-urgent")), b = UrgentCareBanner.key(for: try plan("17-plan-blocked"))
        XCTAssertNotEqual(a, b)
        XCTAssertFalse(HoldAcknowledgement.isAcknowledged(a))
        HoldAcknowledgement.acknowledge(a)
        XCTAssertTrue(HoldAcknowledgement.isAcknowledged(a))
        XCTAssertFalse(HoldAcknowledgement.isAcknowledged(b), "another hold asks again")
    }

    // MARK: tab bar, large text, copy

    func testTheContentEndsAboveTheTabBar() {
        // Figma `880:4403`: the 118 pt area = 20 pt above the bar + 68 pt bar + 30 pt to the bottom edge; the safe area gives part of it.
        XCTAssertEqual(TabBarArea.contentInset(safeBottom: 34), 84)
        XCTAssertEqual(TabBarArea.contentInset(safeBottom: 0), 118)
        XCTAssertEqual(TabBarArea.contentInset(safeBottom: 200), 0)
    }

    /// Figma `889:515` (body +30 %): the strip's geometry follows the text up to × 1.3, never below × 1.
    func testTheWeekStripScalesWithTheTextUpToTheLargeTextFrame() {
        XCTAssertEqual(WeekPanels.scale(bodyScale: 1), 1)
        XCTAssertEqual(WeekPanels.scale(bodyScale: 0.82), 1, "smaller text keeps the base geometry")
        XCTAssertEqual(WeekPanels.scale(bodyScale: 1.12), 1.12, accuracy: 0.0001)
        XCTAssertEqual(WeekPanels.scale(bodyScale: 1.3), 1.3, accuracy: 0.0001)
        XCTAssertEqual(WeekPanels.scale(bodyScale: 3.1), 1.3, accuracy: 0.0001, "the Figma shows no larger strip")
    }

    /// The #99 copy (QRE P1-1): pt-BR from the Figma frames; the clinical lines INTERIM (`.interim`, #87); EN/ES PENDING_TRANSLATION, so
    /// those locales ship the pt-BR text (never a translation invented here) and every key-locale is in `Copy/PENDING_TRANSLATION.txt`.
    func testTheHoldCopyIsSourcedInPtBRAndPendingInENAndES() throws {
        let interim = ["today.hero.urgent.interim", "hold.urgent.label.interim", "hold.urgent.title.interim", "hold.urgent.body.interim",
                       "hold.professional.title.interim", "hold.professional.body.interim"]
        let plain = ["today.hero.held", "today.signal", "hold.meanwhile", "hold.sport.RUN", "hold.sport.STRENGTH", "hold.sport.detail",
                     "hold.note", "hold.understood", "hold.declare"]
        func table(_ lang: String) throws -> [String: String] {
            let path = try XCTUnwrap(Bundle.module.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: lang), lang)
            return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String], lang)
        }
        let pt = try table("pt-BR")
        XCTAssertEqual(pt["today.hero.urgent.interim"], "Pare agora e procure atendimento médico urgente")
        XCTAssertEqual(pt["hold.urgent.title.interim"], "Se for forte ou não passar, ligue para o número de emergência local")
        XCTAssertEqual(pt["hold.urgent.label.interim"], "Urgente")
        XCTAssertNil(pt["hold.urgent.label"], "renamed: the URGENTE label is clinical wording too")
        let pendingFile = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Copy/PENDING_TRANSLATION.txt").standardized
        let pending = Set(try String(contentsOf: pendingFile, encoding: .utf8).split(separator: "\n").filter { !$0.hasPrefix("#") }.map(String.init))
        for lang in ["en", "es"] {
            let t = try table(lang)
            for key in interim + plain {
                XCTAssertFalse((pt[key] ?? "").isEmpty, key)
                XCTAssertEqual(t[key], pt[key], "\(lang) \(key): pending translation ships the pt-BR text")
                XCTAssertTrue(pending.contains("\(key)|\(lang)"), "\(key)|\(lang) listed as pending")
            }
        }
    }
}
