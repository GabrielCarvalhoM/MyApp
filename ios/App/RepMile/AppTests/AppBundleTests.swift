import XCTest

/// #191: the built app's own Info.plist, read from the app that hosts this bundle (`Bundle.main` is RepMile.app). Xcode silently dropped
/// `INFOPLIST_KEY_UIBackgroundModes` from the generated Info.plist, so the GPS stopped whenever the screen locked and a run's distance was cut
/// to straight lines. The key now comes from `RepMile/Info.plist`, merged with the generated keys; these tests fail the suite if it is lost.
final class AppBundleTests: XCTestCase {
    private var info: [String: Any] { Bundle.main.infoDictionary ?? [:] }

    func testTheHostIsTheApp() {
        XCTAssertEqual(Bundle.main.bundleURL.lastPathComponent, "RepMile.app", "these checks must read the built app, not a test runner")
    }

    func testTheAppDeclaresTheLocationBackgroundMode() {
        let modes = info["UIBackgroundModes"] as? [String]
        XCTAssertNotNil(modes, "UIBackgroundModes is missing from RepMile.app/Info.plist: the GPS stops when the screen locks (#191)")
        XCTAssertTrue(modes?.contains("location") == true, "UIBackgroundModes must contain location (#191)")
    }

    /// The explicit Info.plist is merged with the generated one: the generated keys are still there.
    func testTheGeneratedKeysAreStillMerged() {
        XCTAssertEqual(info["CFBundleDisplayName"] as? String, "RepMile")
        XCTAssertFalse((info["NSLocationWhenInUseUsageDescription"] as? String ?? "").isEmpty, "the location purpose string is required")
        XCTAssertNotNil(info["UILaunchScreen"], "the generated launch screen is kept")
        XCTAssertFalse((info["NSHealthShareUsageDescription"] as? String ?? "").isEmpty, "the HealthKit read purpose string is required")
    }

    /// QRE #196 P2-2: this bundle is hosted by RepMile.app, which opens the live composition at launch. The scheme's TestAction gives the
    /// host `-isolatedLiveStores <token>` (ios/App/Composition/Launch.swift), so a test run never opens the standard identity, store or Keychain.
    func testTheHostRunsWithIsolatedLiveStores() {
        let arguments = ProcessInfo.processInfo.arguments
        let i = arguments.firstIndex(of: "-isolatedLiveStores")
        XCTAssertNotNil(i, "the test host must be launched with -isolatedLiveStores (scheme TestAction): \(arguments)")
        if let i { XCTAssertEqual(arguments.indices.contains(i + 1) ? arguments[i + 1] : nil, "repmile-apptests-host") }
    }
}
