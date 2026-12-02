import CoreLocation
import Foundation
import os

/// The device's location for a run: when-in-use authorisation, background updates while a run is active (the app declares the location
/// background mode, checked by `RepMileAppTests`), fitness activity type. Denied, no signal and poor accuracy are visible states; none stops a
/// run by time.
public final class CoreLocationSource: NSObject, LocationSource, CLLocationManagerDelegate {
    public private(set) var state: LocationState = .notRequested
    public var onFix: ((Fix) -> Void)?
    public var onState: ((LocationState) -> Void)?
    public let configuration: LocationConfiguration
    private let manager: CLLocationManager
    /// Between `start()` and `stop()`: an authorisation answered meanwhile restarts the updates.
    private var updating = false
    #if os(iOS)
    /// Held from `start()` to `stop()` (the whole recording, pauses included). What keeps the updates arriving with the screen locked is the
    /// location background mode with `allowsBackgroundLocationUpdates`, started in the foreground. The session (iOS 17+) adds Apple's
    /// declaration of an ongoing background location activity (the indicator, and the requirement of the CLLocationUpdate API). It is kept
    /// as a complement, not relied on as the mechanism. It is created only while the app is in the foreground (`start()` runs from the run
    /// screen or a tap). `CLServiceSession` (iOS 18) is not needed: it governs the authorisation of the CLLocationUpdate/CLMonitor APIs,
    /// and this source uses `CLLocationManager`, whose when-in-use request it already makes.
    private var backgroundSession: CLBackgroundActivitySession?
    #endif

    public convenience init(info: [String: Any]? = Bundle.main.infoDictionary) { self.init(info: info, manager: CLLocationManager()) }

    init(info: [String: Any]?, manager: CLLocationManager) {
        configuration = LocationConfiguration(info: info)
        self.manager = manager
        super.init()
        manager.delegate = self
        manager.activityType = .fitness
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = configuration.distanceFilter
        state = Self.map(manager.authorizationStatus)
    }

    public func start() {
        updating = true
        setIdle(false)   // a run always starts at run precision, whatever a previous paused run left (QRE P1-A)
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        #if os(iOS)
        if configuration.backgroundUpdates {
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
            if backgroundSession == nil { backgroundSession = CLBackgroundActivitySession() }
        } else {
            Self.missingBackgroundMode()
        }
        manager.pausesLocationUpdatesAutomatically = configuration.pausesAutomatically
        #endif
        manager.startUpdatingLocation()
    }

    public func stop() {
        updating = false
        manager.stopUpdatingLocation()
        setIdle(false)
        #if os(iOS)
        backgroundSession?.invalidate(); backgroundSession = nil
        #endif
    }

    /// A paused run (#191 QRE P2-4): the stream stays on (the background continues, nothing is suspended), but coarse and sparse.
    /// Paused fixes are not recorded, so nothing of the measurement depends on them. `resume()` restores the run's precision.
    public func setIdle(_ idle: Bool) {
        manager.desiredAccuracy = idle ? kCLLocationAccuracyHundredMeters : kCLLocationAccuracyBest
        manager.distanceFilter = idle ? LocationConfiguration.idleDistanceFilter : configuration.distanceFilter
    }

    /// Never silent (#191): without the background mode the distance of any run with the screen locked is cut. A fault in every build; a
    /// Debug app stops here (not under XCTest, whose runner has no such mode).
    static func missingBackgroundMode() {
        let message = "UIBackgroundModes lacks location: GPS stops when the screen locks and the run's distance is cut (#191)"
        Logger(subsystem: "fit.vilumo.repmile", category: "RunRecorder").fault("\(message, privacy: .public)")
        #if DEBUG
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil { assertionFailure(message) }
        #endif
    }

    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        set(Self.map(manager.authorizationStatus))
        // The updates were asked before the athlete answered the prompt: start them again now that they may run (idempotent).
        if updating, Self.map(manager.authorizationStatus) == .noSignal { manager.startUpdatingLocation() }
    }

    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        for l in locations {
            onFix?(Fix(t: l.timestamp, lat: l.coordinate.latitude, lon: l.coordinate.longitude, horizontalAccuracy: l.horizontalAccuracy))
        }
    }

    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        set(Self.state(after: error, authorization: manager.authorizationStatus))
    }

    /// #191: CoreLocation also reports `kCLErrorDenied` while the permission prompt is still open (updates started before the answer). The
    /// authorisation decides: "not requested" until the athlete answers, "denied" only when they did (or it is restricted).
    static func state(after error: Error, authorization: CLAuthorizationStatus) -> LocationState {
        (error as? CLError)?.code == .denied ? map(authorization) : .noSignal
    }

    private func set(_ s: LocationState) { state = s; onState?(s) }

    static func map(_ s: CLAuthorizationStatus) -> LocationState {
        switch s {
        case .notDetermined: .notRequested
        case .denied, .restricted: .denied
        default: .noSignal
        }
    }
}
