import Foundation

/// How `CoreLocationSource` drives CoreLocation during a run, derived from the app's Info.plist only (pure, so the package tests check it
/// against the app's real `RepMile/Info.plist`, #191).
public struct LocationConfiguration: Equatable, Sendable {
    /// The app declares `UIBackgroundModes` ∋ `location`: updates continue with the screen locked or the app in the background. Without it
    /// iOS suspends the app, no fix arrives and the distance can only join the last fix to the next one in a straight line (#191). Setting
    /// `allowsBackgroundLocationUpdates` without the mode raises an exception, so it is set only when this is true.
    public let backgroundUpdates: Bool

    /// Never paused by CoreLocation: a stop at a crossing must not end the stream (the athlete pauses, not the system).
    public let pausesAutomatically = false

    /// Every fix CoreLocation computes (about one per second), also while the athlete stands still. A gap in the stream is then a real loss
    /// of signal or of the app, never a stop (`Geo.gapThreshold`). Jitter is filtered where the distance is counted (`Geo.minimumStep`),
    /// not at the source, so the route and the gaps keep every fix. `kCLDistanceFilterNone` is -1.
    public let distanceFilter: Double = -1

    /// While paused: one fix per ~50 m at most (`CoreLocationSource.setIdle`).
    public static let idleDistanceFilter = 50.0

    public init(info: [String: Any]?) {
        backgroundUpdates = (info?["UIBackgroundModes"] as? [String])?.contains("location") == true
    }
}
