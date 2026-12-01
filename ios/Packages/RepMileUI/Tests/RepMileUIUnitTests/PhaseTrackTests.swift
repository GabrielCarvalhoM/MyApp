import CoachingPresentation
import UIKit
import XCTest
@testable import RepMileUI

/// #122: the phase track of Hoje's race card (Figma 20 `519:1101`, race week `576:1455`, large text 83 `889:605`). The names never
/// overlap, for any plan of 4 to 16 weeks, in pt-BR, en and es, from the default text size to the largest accessibility size.
final class PhaseTrackTests: XCTestCase {
    private typealias Phase = TodayContent.Phase
    /// The race card's track on a 393-pt iPhone (Figma: 313), and on narrower and wider phones.
    private let widths: [CGFloat] = [240, 295, 313, 353]

    /// The copy of every engine phase code, per language (`phase.<CODE>` in copy.psv).
    private func phaseNames() throws -> [[String: String]] {
        let psv = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Copy/copy.psv").standardized
        let rows = try String(contentsOf: psv, encoding: .utf8).split(separator: "\n").filter { $0.hasPrefix("phase.") }
            .map { $0.split(separator: "|", omittingEmptySubsequences: false).map(String.init) }
        XCTAssertEqual(rows.count, 6, "six engine phases have copy")
        return (1...3).map { col in Dictionary(uniqueKeysWithValues: rows.map { (String($0[0].dropFirst("phase.".count)), $0[col]) }) }
    }
    private func size(_ text: String, _ category: UIContentSizeCategory) -> CGSize {
        RMFonts.register()
        let pt = UIFontMetrics(forTextStyle: .caption2).scaledValue(for: 10.5, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
        let font = UIFont(name: "Geist", size: pt) ?? .systemFont(ofSize: pt, weight: .medium)
        let r = (text as NSString).boundingRect(with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude),
                                                options: .usesLineFragmentOrigin, attributes: [.font: font], context: nil)
        return CGSize(width: ceil(r.width) + 2, height: ceil(r.height))
    }
    private func phases(_ codes: [String], names: [String: String], now: Int) -> [Phase] {
        codes.enumerated().map { i, c in Phase(id: i, name: names[c], timing: i < now ? -1 : i == now ? 0 : 1, raceWeek: c == "RACE_WEEK") }
    }
    private func assertNoOverlap(_ frames: [CGRect], width: CGFloat, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        for f in frames { XCTAssertTrue(f.minX >= 0 && f.maxX <= width + 0.001, "\(what): \(f) outside 0…\(width)", file: file, line: line) }
        for (i, a) in frames.enumerated() {
            for b in frames[(i + 1)...] {
                let apart = a.maxX + PhaseTrackGeometry.gap <= b.minX + 0.001 || b.maxX + PhaseTrackGeometry.gap <= a.minX + 0.001
                    || a.maxY <= b.minY || b.maxY <= a.minY
                XCTAssertTrue(apart, "\(what): \(a) and \(b) overlap", file: file, line: line)
            }
        }
    }

    /// The Figma frame: 8 weeks (Construção ×3, Específico ×3, Polimento, the race week), week 3 now, a 313-pt track, the Figma text widths.
    /// One row, the race week is the flag, the names sit where the Figma puts the first two (20 and 152.5), the current phase is lit.
    func testTheFigmaEightWeekTrack() {
        let names = ["BUILD": "Construção", "SPECIFIC": "Específico", "TAPER": "Polimento", "RACE_WEEK": "Semana da prova"]
        let geo = PhaseTrackGeometry(phases: phases(["BUILD", "BUILD", "BUILD", "SPECIFIC", "SPECIFIC", "SPECIFIC", "TAPER", "RACE_WEEK"], names: names, now: 2))
        XCTAssertEqual(geo.dots.count, 7, "seven dots and the flag")
        XCTAssertEqual(geo.labelled.map(\.name), ["Construção", "Específico", "Polimento"], "the flag carries no name")
        XCTAssertEqual(geo.labelled.map(\.current), [true, false, false])
        XCTAssertFalse(geo.raceWeekNow)
        XCTAssertEqual(geo.links, [1, 2, 4, 5], "a phase's dots are joined, phases are apart")
        XCTAssertEqual((0..<7).map { geo.center($0, width: 313) }, [6, 49, 92, 135, 178, 221, 264], "the Figma dot centres")
        XCTAssertEqual(geo.flagCenter(width: 313), 307)
        let frames = geo.labelFrames(sizes: [CGSize(width: 58, height: 12), CGSize(width: 51, height: 12), CGSize(width: 50, height: 12)], width: 313)
        XCTAssertEqual(Set(frames.map(\.minY)), [0], "one row")
        XCTAssertEqual(frames[0].minX, 20)
        XCTAssertEqual(frames[1].minX, 152.5)
        assertNoOverlap(frames, width: 313, "Figma")
    }

    /// The race week lights the flag; no dot stands for it.
    func testTheRaceWeekLightsTheFlag() {
        let geo = PhaseTrackGeometry(phases: phases(["BUILD", "TAPER", "RACE_WEEK"], names: ["BUILD": "B", "TAPER": "T"], now: 2))
        XCTAssertTrue(geo.raceWeekNow)
        XCTAssertEqual(geo.dots.count, 2)
        XCTAssertEqual(geo.labelled.map(\.current), [false, false])
    }

    /// A plan whose last week is not the race week keeps every week as a dot, and the flag after them (nothing is assumed).
    func testWithoutARaceWeekEveryWeekIsADot() {
        let geo = PhaseTrackGeometry(phases: phases(["BUILD", "BUILD", "TAPER"], names: ["BUILD": "B", "TAPER": "T"], now: 0))
        XCTAssertEqual(geo.dots.count, 3)
        XCTAssertFalse(geo.raceWeekNow)
        XCTAssertEqual(geo.slots, 4)
    }

    /// The engine's 12-week plan (`P-week-plan`: Base, Construção ×3, Consolidação, Construção ×2, Específico ×3, Polimento, race week),
    /// the one #122 caught as "BaseConstrução": 11 dots and the flag, five names (#163 P18), none overlapping at any text size.
    func testTheEngineTwelveWeekPlanDoesNotOverlap() throws {
        let plan = try Repo.store.decode(PlanView.self, "17-plan-blocked", at: "view")
        let wp = try Repo.store.decode(WeekPlanProjection.self, "P-week-plan")
        XCTAssertEqual(wp.weeks.count, 12)
        let c = TodayContent.build(plan: plan, logged: nil, presentation: nil, weekPlan: wp, holdLayout: true) { _ in .notStartable(reason: .blocked) }
        XCTAssertEqual(c.phases.count, 12, "one phase entry per engine week")
        XCTAssertEqual(c.phases.filter(\.raceWeek).map(\.id), [wp.weeks.last?.index].compactMap { $0 })
        let geo = PhaseTrackGeometry(phases: c.phases)
        XCTAssertEqual(geo.dots.count, 11)
        // #163 P18: "Construção" is named once (the plan's return to it after the consolidation week is not a second name).
        XCTAssertEqual(geo.labelled.map(\.name), ["ESTABLISHMENT", "BUILD", "CONSOLIDATION", "SPECIFIC", "TAPER"].map { L.code("phase", Code(raw: $0)) })
        XCTAssertEqual(geo.labelled.filter(\.current).count, 1)
        for category in [UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityLarge, .accessibilityExtraExtraExtraLarge] {
            for w in widths {
                let frames = geo.labelFrames(sizes: geo.labelled.map { size($0.name ?? "", category) }, width: w)
                assertNoOverlap(frames, width: w, "12 weeks \(category.rawValue) \(w)")
            }
        }
    }

    /// Every plan length from 4 to 16 weeks, a new phase every week (the densest track), every language and text size: no overlap, and
    /// the names stay inside the track.
    func testNoPlanLengthOrTextSizeOverlaps() throws {
        let order = ["ESTABLISHMENT", "BUILD", "CONSOLIDATION", "SPECIFIC", "TAPER"]
        for names in try phaseNames() {
            for weeks in 4...16 {
                let densest = (0..<(weeks - 1)).map { order[$0 % order.count] } + ["RACE_WEEK"]
                let blocks = (0..<(weeks - 1)).map { order[min($0 * order.count / (weeks - 1), order.count - 1)] } + ["RACE_WEEK"]
                for codes in [densest, blocks] {
                    let geo = PhaseTrackGeometry(phases: phases(codes, names: names, now: weeks / 2))
                    for category in [UIContentSizeCategory.large, .accessibilityLarge, .accessibilityExtraExtraExtraLarge] {
                        for w in widths {
                            let frames = geo.labelFrames(sizes: geo.labelled.map { size($0.name ?? "", category) }, width: w)
                            XCTAssertEqual(frames.count, geo.labelled.count)
                            assertNoOverlap(frames, width: w, "\(weeks) weeks \(codes) \(category.rawValue) \(w)")
                        }
                    }
                }
            }
        }
    }
}
