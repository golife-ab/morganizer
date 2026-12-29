import AppKit
import SwiftUI
import XCTest
@testable import MorganizerLib

final class SettingsViewsTests: XCTestCase {
    func testSettingsRootViewKeepsWindowSizeWithQuitFooter() {
        let settings = SettingsStore.shared
        let view = SettingsRootView(
            settings: settings,
            registry: ModuleRegistry.shared,
            appUpdater: AppUpdater.shared,
            islandHotkey: IslandHotkeyController(settings: settings)
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: SettingsRootView.size)
        hosting.layoutSubtreeIfNeeded()

        XCTAssertEqual(SettingsRootView.size.width, 600)
        XCTAssertEqual(SettingsRootView.size.height, 540)
        XCTAssertEqual(hosting.fittingSize.width, SettingsRootView.size.width, accuracy: 1)
        XCTAssertEqual(hosting.fittingSize.height, SettingsRootView.size.height, accuracy: 1)
    }
}
