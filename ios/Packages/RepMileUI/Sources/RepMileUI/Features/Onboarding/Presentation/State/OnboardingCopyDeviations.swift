import Foundation

/// TEMPORARY DEVIATIONS: Figma sentences the engine contradicts today. They stay in `copy.psv` and are hidden only while false; restoring
/// one is flipping its switch (spec F-ONBOARDING-FIGMA §8). The #120 texts (12, 23, 24, 25, 27) replaced the earlier switches (§10).
enum OBCopyDeviation {
    /// 06 `835:2349` per-aim lines (#113 D22) for Hipertrofia, Geral and Manutenção: SSCTR found "mais séries por músculo", "força e
    /// resistência em equilíbrio" and "o suficiente para manter" not true as written against the engine (replay §6). Hidden until Founder
    /// Decision #126; the Força line stays.
    static let showStrengthAimLinesPending126 = false

    static func showsStrengthAimLine(_ aim: StrengthAim) -> Bool { aim == .strength || showStrengthAimLinesPending126 }
}
