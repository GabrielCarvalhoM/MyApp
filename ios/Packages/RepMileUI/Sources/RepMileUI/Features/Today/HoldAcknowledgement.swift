import Observation

/// The holds whose instruction the athlete acknowledged with "Entendi" in this process (#99). Nothing is persisted or sent: a new hold
/// (another key) asks again, and so does the next launch.
@MainActor
enum HoldAcknowledgement {
    private static var keys: Set<String> = []
    static func acknowledge(_ key: String) { keys.insert(key) }
    static func isAcknowledged(_ key: String) -> Bool { keys.contains(key) }
    /// Tests only: a clean slate per test.
    static func reset() { keys = [] }
}

/// "Entendi" for the hold on screen (QRE P3, #99): acknowledged per hold key, and re-read when the key changes while Hoje stays on screen,
/// so a new hold asks again. The meaning of "Entendi" on Hoje is an open Founder decision; this keeps it to an in-memory acknowledgement.
@Observable @MainActor
final class HoldAcknowledgementState {
    private(set) var key: String
    private(set) var acknowledged: Bool

    init(key: String) {
        self.key = key
        acknowledged = HoldAcknowledgement.isAcknowledged(key)
    }

    /// The hold now on screen.
    func show(_ newKey: String) {
        key = newKey
        acknowledged = HoldAcknowledgement.isAcknowledged(newKey)
    }

    func acknowledge() {
        HoldAcknowledgement.acknowledge(key)
        acknowledged = true
    }
}
