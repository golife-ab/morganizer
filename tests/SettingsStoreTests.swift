import XCTest
@testable import MorganizerLib

final class SettingsStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var store: SettingsStore!

    override func setUp() {
        suiteName = "morganizer.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        store = SettingsStore(defaults: defaults)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        suiteName = nil
        defaults = nil
        store = nil
    }

    func testModuleEnabledDefaultsToTrueWhenUnset() {
        XCTAssertTrue(store.isModuleEnabled(id: "media"))
    }

    func testModuleEnabledPersistsFalse() {
        store.setModuleEnabled(id: "hud", enabled: false)
        XCTAssertFalse(store.isModuleEnabled(id: "hud"))
        XCTAssertFalse(defaults.bool(forKey: store.moduleEnabledKey("hud")))
    }

    func testLaunchAtLoginPersists() {
        store.launchAtLogin = true
        XCTAssertTrue(defaults.bool(forKey: "se.golife.morganizer.launchAtLogin"))
    }

    func testIslandStyleDefaultsToAutomatic() {
        XCTAssertEqual(store.islandStyle, .automatic)
    }

    func testIslandStylePersists() {
        store.islandStyle = .dynamicIsland
        XCTAssertEqual(defaults.string(forKey: "se.golife.morganizer.islandStyle"), "dynamicIsland")
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.islandStyle, .dynamicIsland)
    }

    func testAccessibilitySetupDismissalPersistsAndResets() {
        XCTAssertFalse(store.accessibilitySetupDismissed)
        store.dismissAccessibilitySetup()
        XCTAssertTrue(defaults.bool(forKey: "se.golife.morganizer.accessibilitySetupDismissed"))
        store.resetAccessibilitySetupDismissal()
        XCTAssertFalse(store.accessibilitySetupDismissed)
        XCTAssertFalse(defaults.bool(forKey: "se.golife.morganizer.accessibilitySetupDismissed"))
    }
}