import RunRecorder
import XCTest
@testable import RepMileUI

/// #163 B6 (`879:2039`, `879:2087`, `659:383`): the run screen's step words come from the recorder's steps only.
final class RunStepTextTests: XCTestCase {
    /// A threshold session as the recorder flattens it: warm-up, 3 × (5 min work, 2 min recovery) without the last recovery, cool-down.
    private let threshold: [RecorderStep] = [
        .init(kind: "WARMUP", target: .seconds(600)),
        .init(kind: "WORK", target: .seconds(300)), .init(kind: "RECOVERY", target: .seconds(120)),
        .init(kind: "WORK", target: .seconds(300)), .init(kind: "RECOVERY", target: .seconds(120)),
        .init(kind: "WORK", target: .seconds(300)),
        .init(kind: "COOLDOWN", target: .seconds(600)),
    ]

    func testWorkBlocksAreCountedAmongTheWorkBlocks() {
        XCTAssertEqual(RunStepText.headline(steps: threshold, index: 3), "Bloco 2 de 3")
        XCTAssertEqual(RunStepText.headline(steps: threshold, index: 5), "Bloco 3 de 3")
        XCTAssertEqual(RunStepText.headline(steps: threshold, index: 0), "Aquecimento")
        XCTAssertEqual(RunStepText.headline(steps: threshold, index: 4), "Recuperação")
        XCTAssertEqual(RunStepText.headline(steps: threshold, index: 9), "", "no step: nothing said")
    }

    func testNextNamesTheFollowingStepAndItsTarget() {
        XCTAssertEqual(RunStepText.next(steps: threshold, index: 3), "Recuperação de 2 min")
        XCTAssertEqual(RunStepText.next(steps: [.init(kind: "STEADY", target: .seconds(90)), .init(kind: "WORK", target: .metres(1000))], index: 0),
                       "Bloco forte de 1 km", "a distance step keeps its distance, never converted to time")
        XCTAssertEqual(RunStepText.next(steps: [.init(kind: "WORK", target: .seconds(300)), .init(kind: "RECOVERY", target: .seconds(90))], index: 0),
                       "Recuperação de 1:30")
        XCTAssertNil(RunStepText.next(steps: threshold, index: 6), "after the last step there is no 'A seguir'")
    }

    func testPausedCaptionSaysWhatIsPausedWithoutAPauseTimer() {
        XCTAssertEqual(RunStepText.pausedCaption(steps: threshold, index: 3), "em pausa · Bloco 2 de 3 · restantes")
    }
}
