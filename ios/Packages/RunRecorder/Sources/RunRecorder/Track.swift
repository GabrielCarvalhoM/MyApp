import Foundation

/// When one running segment began and, once paused or finished, ended (#191: the edges of the signal-gap facts).
public struct SegmentSpan: Codable, Equatable, Sendable {
    public var start: Date
    public var end: Date?
}

/// A stretch of a running segment with no usable fix for longer than `Geo.gapThreshold` (#191): the app was suspended, the signal was lost
/// or every fix was too imprecise. A fact about the recording only: nothing is shown or sent. The path inside is unknown, so the distance
/// counts at most the straight line across an interior gap (a lower bound), and nothing across a gap at a segment's start or end. Nothing is
/// ever interpolated.
public struct SignalGap: Codable, Equatable, Sendable {
    public let segment: Int
    public let start: Date
    public let end: Date
    /// The straight line between the usable fixes on each side; nil when the gap opens or closes the segment (no fix on one side).
    public let chordMetres: Double?
    public var seconds: TimeInterval { end.timeIntervalSince(start) }
}

enum Geo {
    /// Great-circle distance in metres (haversine, mean Earth radius).
    static func metres(_ a: Fix, _ b: Fix) -> Double {
        let r = 6_371_000.0, p = Double.pi / 180
        let dLat = (b.lat - a.lat) * p, dLon = (b.lon - a.lon) * p
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(a.lat * p) * cos(b.lat * p) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * asin(min(1, sqrt(h)))
    }
    /// The fixes the recorder trusts for distance (accuracy ≤ 30 m), the threshold of "precisão ruim".
    static let usableAccuracy = 30.0
    static func usable(_ f: Fix) -> Bool { f.horizontalAccuracy >= 0 && f.horizontalAccuracy <= usableAccuracy }

    /// A leg is counted only once the position has moved at least this far from the last counted fix: the jitter of a standing athlete is
    /// not distance. The same 5 m the source used to filter (`distanceFilter = 5` before #191), now applied here so every fix still reaches
    /// the route and the gap detection. At running pace a counted leg is 5–10 m, which shortens a 20 m-radius bend by under 0.5%.
    static let minimumStep = 5.0

    /// Longer than this without a usable fix is a signal gap. CoreLocation delivers about one fix per second while updating (distance filter
    /// none, so also when standing still): ten missed fixes is no delivery jitter. At running pace (2.5–5 m/s) it is 25–50 m of path,
    /// the scale of a street corner, beyond which a straight line can begin to cut real distance.
    static let gapThreshold: TimeInterval = 10

    struct Leg { let from: Fix; let to: Fix; let metres: Double }

    /// The legs the distance counts, in order: between usable fixes of the same segment, from the last counted fix, once it is
    /// `minimumStep` away. Never across a pause (a new segment starts from its own first fix).
    static func legs(_ fixes: [Fix]) -> [Leg] {
        var legs: [Leg] = []
        var anchor: Fix?
        for f in fixes where usable(f) {
            guard let a = anchor, a.segment == f.segment else { anchor = f; continue }
            let d = metres(a, f)
            if d >= minimumStep { legs.append(Leg(from: a, to: f, metres: d)); anchor = f }
        }
        return legs
    }

    static func distance(_ fixes: [Fix]) -> Double { legs(fixes).reduce(0) { $0 + $1.metres } }

    /// The signal gaps of a recording. `spans` gives each segment's start and end (absent in a recording written before #191: then only the
    /// gaps between fixes); a segment still open ends at `now` (the live screen), or is left open when `now` is nil.
    static func gaps(_ fixes: [Fix], spans: [Int: SegmentSpan]?, now: Date?) -> [SignalGap] {
        let bySegment = Dictionary(grouping: fixes.filter(usable), by: \.segment)
        let segments = Set(bySegment.keys).union(spans.map { Array($0.keys) } ?? []).sorted()
        var gaps: [SignalGap] = []
        for s in segments {
            let ok = bySegment[s] ?? []
            let span = spans?[s]
            let end = span?.end ?? now
            guard let first = ok.first, let last = ok.last else {
                if let start = span?.start, let end, end.timeIntervalSince(start) > gapThreshold {
                    gaps.append(SignalGap(segment: s, start: start, end: end, chordMetres: nil))
                }
                continue
            }
            if let start = span?.start, first.t.timeIntervalSince(start) > gapThreshold {
                gaps.append(SignalGap(segment: s, start: start, end: first.t, chordMetres: nil))
            }
            for (a, b) in zip(ok, ok.dropFirst()) where b.t.timeIntervalSince(a.t) > gapThreshold {
                gaps.append(SignalGap(segment: s, start: a.t, end: b.t, chordMetres: metres(a, b)))
            }
            if let end, end.timeIntervalSince(last.t) > gapThreshold {
                gaps.append(SignalGap(segment: s, start: last.t, end: end, chordMetres: nil))
            }
        }
        return gaps
    }

    /// The time of each kilometre, unchanged by #191 except that it follows the counted legs: a split closes at the fix where the counted
    /// distance passes each kilometre (clock time between those fixes, so a pause inside a kilometre is in its split).
    static func splits(_ fixes: [Fix]) -> [Double] {
        var splits: [Double] = [], acc = 0.0
        var lastSplitAt = fixes.first(where: usable)?.t
        for leg in legs(fixes) {
            acc += leg.metres
            if acc >= 1000, let start = lastSplitAt { splits.append(leg.to.t.timeIntervalSince(start)); acc -= 1000; lastSplitAt = leg.to.t }
        }
        return splits
    }
}
