import Foundation
@testable import RunRecorder

/// #191 replays: a SYNTHETIC route and GPS only (a parametric curve around an arbitrary origin, a seeded noise model). No real person's
/// location is used anywhere (the repository is public; a route is private data).
struct SyntheticTrack {
    /// The route as a dense polyline (lat, lon) and its true length (haversine over the dense polyline, the same metric the recorder uses).
    let dense: [(lat: Double, lon: Double)]
    let trueMetres: Double
    /// Cumulative true length at each dense point.
    private let cumulative: [Double]

    static let origin = (lat: -23.55, lon: -46.63)
    static let metresPerDegLat = 111_195.0

    /// A closed curvy loop: an ellipse with two superposed wiggles (bends of ~40–80 m radius), scaled to `length` metres.
    init(length: Double = 2500, points: Int = 40_000) {
        func raw(_ u: Double) -> (x: Double, y: Double) {
            (330 * cos(u) + 35 * cos(7 * u), 250 * sin(u) + 30 * sin(5 * u))
        }
        func toGeo(_ p: (x: Double, y: Double), scale: Double) -> (lat: Double, lon: Double) {
            let lat = Self.origin.lat + p.y * scale / Self.metresPerDegLat
            let lon = Self.origin.lon + p.x * scale / (Self.metresPerDegLat * cos(Self.origin.lat * .pi / 180))
            return (lat, lon)
        }
        func polyline(scale: Double) -> [(lat: Double, lon: Double)] {
            (0...points).map { toGeo(raw(2 * .pi * Double($0) / Double(points)), scale: scale) }
        }
        let unit = Self.length(of: polyline(scale: 1))
        dense = polyline(scale: length / unit.last!)
        cumulative = Self.length(of: dense)
        trueMetres = cumulative.last!
    }

    private static func length(of line: [(lat: Double, lon: Double)]) -> [Double] {
        var acc = [0.0]
        for (a, b) in zip(line, line.dropFirst()) {
            acc.append(acc.last! + Geo.metres(Fix(t: .distantPast, lat: a.lat, lon: a.lon, horizontalAccuracy: 0),
                                               Fix(t: .distantPast, lat: b.lat, lon: b.lon, horizontalAccuracy: 0)))
        }
        return acc
    }

    /// The true position after `metres` along the route (linear inside a dense step of ~6 cm).
    func position(at metres: Double) -> (lat: Double, lon: Double) {
        let d = min(max(0, metres), trueMetres)
        var lo = 0, hi = cumulative.count - 1
        while hi - lo > 1 { let mid = (lo + hi) / 2; if cumulative[mid] <= d { lo = mid } else { hi = mid } }
        let span = cumulative[hi] - cumulative[lo], f = span > 0 ? (d - cumulative[lo]) / span : 0
        return (dense[lo].lat + f * (dense[hi].lat - dense[lo].lat), dense[lo].lon + f * (dense[hi].lon - dense[lo].lon))
    }

    /// The straight line between the true positions at two along-route distances.
    func chord(from a: Double, to b: Double) -> Double {
        let p = position(at: a), q = position(at: b)
        return Geo.metres(Fix(t: .distantPast, lat: p.lat, lon: p.lon, horizontalAccuracy: 0), Fix(t: .distantPast, lat: q.lat, lon: q.lon, horizontalAccuracy: 0))
    }
}

/// A deterministic generator (SplitMix64) with Gaussian draws (Box–Muller).
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func uniform() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func gaussian() -> Double { sqrt(-2 * log(max(uniform(), .leastNonzeroMagnitude))) * cos(2 * .pi * uniform()) }
}

/// The GPS model of the replays: about one fix per second at a steady running pace. The error is what a phone's filtered GPS shows: a slowly
/// wandering bias (AR(1), `biasSigma` per axis, correlation time `biasTau`) plus a small independent jitter (`jitterSigma`), a reported
/// accuracy of 4–12 m, and a few imprecise fixes (accuracy 45 m, off by ~20 m) that the recorder must drop.
struct GPSModel {
    var speed = 3.3
    var biasSigma = 3.0
    var biasTau = 120.0
    var jitterSigma = 0.3
    var imprecise = 0.02
    var seed: UInt64 = 191

    func fixes(on track: SyntheticTrack, from t0: Date) -> [Fix] {
        var rng = SeededRandom(seed: seed)
        let rho = exp(-1 / biasTau), drive = biasSigma * sqrt(1 - rho * rho)
        var bx = biasSigma * rng.gaussian(), by = biasSigma * rng.gaussian()
        let seconds = Int((track.trueMetres / speed).rounded(.up))
        let mPerDegLon = SyntheticTrack.metresPerDegLat * cos(SyntheticTrack.origin.lat * .pi / 180)
        return (0...seconds).map { k in
            bx = rho * bx + drive * rng.gaussian(); by = rho * by + drive * rng.gaussian()
            let bad = rng.uniform() < imprecise
            let ex = bx + jitterSigma * rng.gaussian() + (bad ? 20 * rng.gaussian() : 0)
            let ey = by + jitterSigma * rng.gaussian() + (bad ? 20 * rng.gaussian() : 0)
            let p = track.position(at: Double(k) * speed)
            return Fix(t: t0.addingTimeInterval(Double(k)), lat: p.lat + ey / SyntheticTrack.metresPerDegLat, lon: p.lon + ex / mPerDegLon,
                       horizontalAccuracy: bad ? 45 : 4 + 8 * rng.uniform())
        }
    }
}

/// What iOS does with the stream while the screen is locked, as this replay ASSUMES it (only the iPhone checkpoint proves it): with
/// background location updates allowed the fixes keep arriving; without them the app is suspended and none arrives until it is reopened.
func delivered(_ fixes: [Fix], lockedFrom: Date, lockedUntil: Date, configuration: LocationConfiguration) -> [Fix] {
    configuration.backgroundUpdates ? fixes : fixes.filter { $0.t <= lockedFrom || $0.t >= lockedUntil }
}
