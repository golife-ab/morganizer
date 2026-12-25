import Combine
import SwiftUI
import XCTest
@testable import MorganizerLib

private final class DemoModule: MorganizerModule {
    let id: String
    let title: String
    let systemImage: String
    @Published var isEnabled: Bool
    private(set) var didStart = false
    private(set) var didStop = false
    private(set) var startCount = 0
    private(set) var stopCount = 0

    init(id: String, title: String) {
        self.id = id
        self.title = title
        systemImage = "star"
        isEnabled = true
    }

    func compactContent() -> some View { Text(title) }
    func expandedContent() -> some View { Text(title) }
    func start() {
        didStart = true
        startCount += 1
    }

    func stop() {
        didStop = true
        stopCount += 1
    }
}

final class ModuleRegistryTests: XCTestCase {
    func testStartsEmpty() {
        let registry = ModuleRegistry(settings: SettingsStore(defaults: UserDefaults(suiteName: "reg.empty")!))
        XCTAssertTrue(registry.modules.isEmpty)
        XCTAssertTrue(registry.enabledModules().isEmpty)
    }

    func testRegisterSortsAndStarts() {
        let suite = "reg.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsStore(defaults: defaults)
        let registry = ModuleRegistry(settings: settings)

        let beta = DemoModule(id: "b", title: "Beta")
        let alpha = DemoModule(id: "a", title: "Alpha")
        registry.register(beta)
        registry.register(alpha)

        XCTAssertEqual(registry.modules.map(\.id), ["a", "b"])
        registry.startAll()
        XCTAssertTrue(alpha.didStart)
        XCTAssertTrue(beta.didStart)

        registry.stopAll()
        XCTAssertTrue(alpha.didStop)
        defaults.removePersistentDomain(forName: suite)
    }

    func testUnregisterStopsModule() {
        let suite = "reg.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let registry = ModuleRegistry(settings: SettingsStore(defaults: defaults))
        let module = DemoModule(id: "x", title: "X")
        registry.register(module)
        registry.unregister(id: "x")
        XCTAssertTrue(module.didStop)
        XCTAssertNil(registry.module(id: "x"))
        defaults.removePersistentDomain(forName: suite)
    }

    func testDisablingModuleStopsAndHidesFromEnabledList() {
        let suite = "reg.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsStore(defaults: defaults)
        let registry = ModuleRegistry(settings: settings)
        let module = DemoModule(id: "media", title: "Media")
        registry.register(module)
        registry.startAll()
        XCTAssertEqual(registry.enabledModules().count, 1)

        settings.setModuleEnabled(id: "media", enabled: false)

        XCTAssertFalse(module.isEnabled)
        XCTAssertEqual(module.stopCount, 1)
        XCTAssertTrue(registry.enabledModules().isEmpty)

        settings.setModuleEnabled(id: "media", enabled: true)

        XCTAssertTrue(module.isEnabled)
        XCTAssertEqual(module.startCount, 2)
        XCTAssertEqual(registry.enabledModules().count, 1)
        defaults.removePersistentDomain(forName: suite)
    }

    func testHidingEnabledModuleKeepsItRunningAndRemovesIslandTab() {
        let suite = "reg.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsStore(defaults: defaults)
        let registry = ModuleRegistry(settings: settings)
        let module = DemoModule(id: "media", title: "Media")
        registry.register(module)
        registry.startAll()

        settings.setModuleShownInIsland(id: "media", shown: false)

        XCTAssertTrue(module.isEnabled)
        XCTAssertEqual(module.stopCount, 0)
        XCTAssertEqual(registry.enabledModules().map(\.id), ["media"])
        XCTAssertTrue(registry.islandModules().isEmpty)

        settings.setModuleShownInIsland(id: "media", shown: true)
        XCTAssertEqual(registry.islandModules().map(\.id), ["media"])
        defaults.removePersistentDomain(forName: suite)
    }

    func testDisablingModuleStopsItAndRemovesIslandTab() {
        let suite = "reg.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsStore(defaults: defaults)
        let registry = ModuleRegistry(settings: settings)
        let module = DemoModule(id: "clipboard", title: "Clipboard")
        registry.register(module)
        registry.startAll()
        settings.setModuleShownInIsland(id: "clipboard", shown: true)

        settings.setModuleEnabled(id: "clipboard", enabled: false)

        XCTAssertFalse(module.isEnabled)
        XCTAssertEqual(module.stopCount, 1)
        XCTAssertTrue(registry.enabledModules().isEmpty)
        XCTAssertTrue(registry.islandModules().isEmpty)
        defaults.removePersistentDomain(forName: suite)
    }

    func testIslandModulesPreserveEnabledOrderAndSkipHiddenTabs() {
        let suite = "reg.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsStore(defaults: defaults)
        let registry = ModuleRegistry(settings: settings)
        registry.register(DemoModule(id: "media", title: "Media"))
        registry.register(DemoModule(id: "notes", title: "Notes"))
        registry.register(DemoModule(id: "hud", title: "HUD"))

        settings.setModuleShownInIsland(id: "notes", shown: false)
        settings.setModuleEnabled(id: "hud", enabled: false)

        XCTAssertEqual(registry.enabledModules().map(\.id), ["media", "notes"])
        XCTAssertEqual(registry.islandModules().map(\.id), ["media"])
        defaults.removePersistentDomain(forName: suite)
    }
}