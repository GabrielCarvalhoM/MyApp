import CoachingPresentation
import Foundation
import RunRecorder

/// The words of the run screen's step (Figma `879:2039`, `879:2087`, `659:383`), from the recorder's steps only: "Bloco 2 de 3" for a work
/// block (counted among the work blocks), the step's name otherwise; "A seguir" names the next step and its target.
enum RunStepText {
    static func headline(steps: [RecorderStep], index: Int) -> String {
        guard steps.indices.contains(index) else { return "" }
        let s = steps[index]
        if s.kind == "WORK" {
            let work = steps.indices.filter { steps[$0].kind == "WORK" }
            if let n = work.firstIndex(of: index) { return L.f("run.block", "\(n + 1)", "\(work.count)") }
        }
        return L.code("step", Code(raw: s.kind)) ?? L.f("run.step", "\(index + 1)", "\(steps.count)")
    }

    /// "Recuperação de 2 min", "Bloco forte de 1 km"; nil after the last step.
    static func next(steps: [RecorderStep], index: Int) -> String? {
        guard steps.indices.contains(index + 1) else { return nil }
        let s = steps[index + 1]
        let name = L.code("step", Code(raw: s.kind)) ?? ""
        switch s.target {
        case .seconds(let sec):
            let target = sec.truncatingRemainder(dividingBy: 60) == 0 ? L.f("common.minutes", Fmt.minutes(sec / 60)) : Fmt.clock(sec)
            return L.f("run.next.detail", name, target)
        case .metres(let m): return L.f("run.next.detail", name, Fmt.distance(km: m / 1000))
        }
    }

    /// "em pausa · Bloco 2 de 3": what is paused, without a pause timer the recorder does not keep.
    static func pausedCaption(steps: [RecorderStep], index: Int) -> String {
        L.f("run.pausedCaption", headline(steps: steps, index: index))
    }
}
