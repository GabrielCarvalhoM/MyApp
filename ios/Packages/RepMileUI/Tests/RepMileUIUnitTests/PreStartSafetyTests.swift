import CoachingPresentation
import XCTest
@testable import RepMileUI

/// QRE #188 P1-1 / P2-a / P2-b: where a "sim" goes outside Hoje before the plan's first day (`PlanStart.signsRoute`, shared by the run report
/// and the history correction), and the interim notice's copy in every language (the #99 precedent: never a Portuguese line in en/es).
final class PreStartSafetyTests: XCTestCase {
    private func plan(_ name: String) throws -> PlanView { try Repo.store.decode(PlanView.self, name, at: "view") }

    private static let allNo = Dictionary(uniqueKeysWithValues: PreStartSigns.urgent.map { ($0, false) })

    func testBeforeTheStartWithTheGateClosedTheLinesDecide() throws {
        let p = try plan("i178-thu-plan")   // picked on Tuesday 1 Dec, starts Thursday 3 Dec
        XCTAssertNotNil(PlanStart.notStarted(p), "the capture is before the plan's first day")
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false), .preStart(.none), "nothing asked yet")
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, asked: true), .preStart(.ask), "no answer is not no")
        var partial = Self.allNo; partial["faintingOrDizziness"] = nil
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, asked: true, signs: partial), .preStart(.ask), "four of five is not done")
        XCTAssertFalse(PreStartSigns.complete(partial))
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, asked: true, signs: Self.allNo), .preStart(.neutral))
        for sign in PreStartSigns.urgent {
            var yes = Self.allNo; yes[sign] = true
            XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, asked: true, signs: yes), .preStart(.urgent), sign)
            XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, asked: true, signs: yes, eligibilityFlag: true), .preStart(.urgent),
                           "an urgent sign outranks a flag (C7)")
        }
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, eligibilityFlag: true), .preStart(.professional), "C8: a flag never stops at Salvo")
        XCTAssertEqual(PlanStart.signsRoute(p, gateOpen: false, asked: true, signs: Self.allNo, eligibilityFlag: true), .preStart(.professional),
                       "the professional banner wins over the neutral line (C6, C7)")
    }

    /// The five lines are the engine's `URGENT_SIGNS`, in its order (`CoachingCore/src/v1-f08.mjs`), each with existing copy.
    func testTheLinesAreTheEnginesUrgentSigns() throws {
        let src = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../../CoachingCore/src/v1-f08.mjs").standardized, encoding: .utf8)
        func map(_ name: String) -> [String: String] {
            guard let r = src.range(of: "export const \(name)=Object.freeze({") else { return [:] }
            let body = src[r.upperBound...].prefix { $0 != "}" }
            return Dictionary(uniqueKeysWithValues: body.split(separator: ",").compactMap { pair -> (String, String)? in
                let kv = pair.split(separator: ":"); guard kv.count == 2 else { return nil }
                return (String(kv[0]).trimmingCharacters(in: .whitespaces), String(kv[1]).trimmingCharacters(in: CharacterSet(charactersIn: "' ")))
            })
        }
        let ws = map("WARNING_SIGNS"), ex = map("EXERCISE_SIGNS")
        let line = try XCTUnwrap(src.components(separatedBy: "\n").first { $0.hasPrefix("export const URGENT_SIGNS") })
        let ids = line.components(separatedBy: "[")[1].components(separatedBy: "]")[0].split(separator: ",").map { String($0).components(separatedBy: ".")[1] }
        XCTAssertEqual(ids.map { ws[$0] ?? ex[$0] ?? "?" }, PreStartSigns.urgent)
        for sign in PreStartSigns.urgent { XCTAssertNotNil(L.code("sign", Code(raw: sign)), sign) }
    }

    func testBeforeTheStartWithTheGateOpenNotFeeling100Opens() throws {
        XCTAssertEqual(PlanStart.signsRoute(try plan("i178-thu-plan"), gateOpen: true), .notFeeling)
        XCTAssertEqual(PlanStart.signsRoute(try plan("i178-thu-plan"), gateOpen: true, asked: true, signs: ["breathlessAtRest": true]), .notFeeling,
                       "with the gate open the engine routes the signs (#161)")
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
