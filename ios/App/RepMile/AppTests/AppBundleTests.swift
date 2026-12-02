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
    }
}
