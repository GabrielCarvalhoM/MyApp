import CoachingPresentation
import XCTest
@testable import RepMileUI

/// QRE #188 P1-1 / P2-a / P2-b: where a "sim" goes outside Hoje before the plan's first day (`PlanStart.signsRoute`, shared by the run report
/// and the history correction), and the interim notice's copy in every language (the #99 precedent: never a Portuguese line in en/es).
final class PreStartSafetyTests: XCTestCase {
    private func plan(_ name: String) throws -> PlanView { try Repo.store.decode(PlanView.self, name, at: "view") }

    func testBeforeTheStartWithTheGateClosedTheNoticeShows() throws {
        let p = try plan("i178-thu-plan")   // picked on Tuesday 1 Dec, starts Thursday 3 Dec
        XCTAssertNotNil(PlanStart.notStarted(p), "the capture is before the plan's first day")
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false), .interimNotice)
    }

    func testBeforeTheStartWithTheGateOpenNotFeeling100Opens() throws {
        XCTAssertEqual(PlanStart.signsRoute(try plan("i178-thu-plan"), gateOpen: true), .notFeeling)
    }

    func testOnceThePlanHasStartedNotFeeling100Opens() throws {
        let p = try plan("double-day-plan")
        XCTAssertNil(PlanStart.notStarted(p))
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false), .notFeeling)
        XCTAssertEqual(PlanStart.signsRoute(nil, gateOpen: false), .notFeeling, "no plan view: nothing says the plan has not started")
    }

    func testTheNoticeIsTheFullCardInPortuguese() {
        let k = PreStartUrgentNotice.keys(in: "pt-BR")
        XCTAssertEqual(k.label, "hold.urgent.label.interim")
        XCTAssertEqual(k.title, "today.hero.urgent.interim")
        XCTAssertEqual(k.lines, ["hold.urgent.title.interim", "hold.urgent.body.interim"])
    }

    /// en/es: the #73 title, translated and with no plan claim; no line pending translation.
    func testTheNoticeNeverShowsPortugueseInEnglishOrSpanish() {
        for lang in ["en", "es"] {
            let k = PreStartUrgentNotice.keys(in: lang)
            XCTAssertNil(k.label, lang)
            XCTAssertEqual(k.title, "state.blocked.urgent.title.interim", lang)
            XCTAssertEqual(k.lines, [], lang)
            XCTAssertTrue(L.translated([k.title] + k.lines, in: lang), lang)
        }
    }

    /// The 508:69 headline keys are pending in en/es: Hoje falls back to the translated "two today" headline there.
    func testTheDoneAndLeftHeadlineFallsBackOutsidePortuguese() {
        for lang in ["en", "es"] {
            XCTAssertFalse(L.translated(["today.hero.doneSport.STRENGTH", "today.hero.left.EASY"], in: lang), lang)
            XCTAssertTrue(L.translated(["today.hero.two", "today.hero.pair"], in: lang), lang)
        }
        XCTAssertTrue(L.translated(["today.hero.doneSport.STRENGTH", "today.hero.left.EASY"], in: "pt-BR"))
    }
}
