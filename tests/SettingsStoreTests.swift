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

    func testShowInIslandDefaultsToTrueWhenUnset() {
        XCTAssertTrue(store.preferredShowInIsland(id: "media"))
        XCTAssertTrue(store.isModuleShownInIsland(id: "media"))
        XCTAssertNil(defaults.object(forKey: store.moduleShowInIslandKey("media")))
    }

    func testExistingEnabledModulesStayVisibleWithoutShowInIslandKey() {
        defaults.set(true, forKey: store.moduleEnabledKey("clipboard"))
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertTrue(reloaded.isModuleEnabled(id: "clipboard"))
        XCTAssertTrue(reloaded.isModuleShownInIsland(id: "clipboard"))
    }

    func testExistingDisabledModulesStayDisabledAndHidden() {
        store.setModuleEnabled(id: "hud", enabled: false)
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertFalse(reloaded.isModuleEnabled(id: "hud"))
        XCTAssertFalse(reloaded.isModuleShownInIsland(id: "hud"))
        XCTAssertTrue(reloaded.preferredShowInIsland(id: "hud"))
    }

    func testShowInIslandPersistsIndependentlyOfEnabled() {
        store.setModuleShownInIsland(id: "media", shown: false)
        XCTAssertTrue(store.isModuleEnabled(id: "media"))
        XCTAssertFalse(store.preferredShowInIsland(id: "media"))
        XCTAssertFalse(store.isModuleShownInIsland(id: "media"))
        XCTAssertFalse(defaults.bool(forKey: store.moduleShowInIslandKey("media")))

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertTrue(reloaded.isModuleEnabled(id: "media"))
        XCTAssertFalse(reloaded.isModuleShownInIsland(id: "media"))
    }

    func testDisablingModuleHidesItFromIslandWithoutClearingPreference() {
        store.setModuleShownInIsland(id: "focus", shown: true)
        store.setModuleEnabled(id: "focus", enabled: false)
        XCTAssertFalse(store.isModuleShownInIsland(id: "focus"))
        XCTAssertTrue(store.preferredShowInIsland(id: "focus"))

        store.setModuleEnabled(id: "focus", enabled: true)
        XCTAssertTrue(store.isModuleShownInIsland(id: "focus"))
    }

    func testShowInIslandCannotChangeWhileModuleIsDisabled() {
        store.setModuleShownInIsland(id: "shelf", shown: false)
        store.setModuleEnabled(id: "shelf", enabled: false)
        store.setModuleShownInIsland(id: "shelf", shown: true)
        XCTAssertFalse(store.preferredShowInIsland(id: "shelf"))
        XCTAssertFalse(store.isModuleShownInIsland(id: "shelf"))
    }

    func testReenabledModuleRestoresHiddenIslandPreference() {
        store.setModuleShownInIsland(id: "system", shown: false)
        store.setModuleEnabled(id: "system", enabled: false)
        store.setModuleEnabled(id: "system", enabled: true)
        XCTAssertTrue(store.isModuleEnabled(id: "system"))
        XCTAssertFalse(store.isModuleShownInIsland(id: "system"))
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