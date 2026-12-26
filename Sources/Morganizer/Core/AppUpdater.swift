import Combine
import Foundation
import Sparkle

/// Owns the Sparkle 2 standard updater for the app lifetime.
final class AppUpdater: ObservableObject {
    static let shared = AppUpdater()

    let controller: SPUStandardUpdaterController

    @Published private(set) var canCheckForUpdates = false

    private var cancellables = Set<AnyCancellable>()

    var updater: SPUUpdater { controller.updater }

    private init() {
        // Unit tests render Settings with the shared updater. Starting Sparkle inside
        // the test runner leaves the main queue stalled, so keep it stopped under XCTest.
        let isRunningTests = NSClassFromString("XCTestCase") != nil
        controller = SPUStandardUpdaterController(
            startingUpdater: !isRunningTests,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )
        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] value in
                self?.canCheckForUpdates = value
            }
            .store(in: &cancellables)
    }

    func checkForUpdates() {
        controller.checkForUpdates(nil)
    }
}
