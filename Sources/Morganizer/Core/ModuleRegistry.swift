import Combine
import Foundation

/// Single registration point for feature modules. Empty until Phase 3 registrations land.
public final class ModuleRegistry: ObservableObject {
    public static let shared = ModuleRegistry()

    @Published private(set) var modules: [any MorganizerModule] = []
    private let settings: SettingsStore
    private var cancellables = Set<AnyCancellable>()

    public init(settings: SettingsStore = .shared) {
        self.settings = settings
        settings.moduleEnabledChanged
            .sink { [weak self] change in
                self?.applyModuleEnabledChange(id: change.id, enabled: change.enabled)
            }
            .store(in: &cancellables)
        settings.moduleIslandVisibilityChanged
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    public func register(_ module: any MorganizerModule) {
        guard !modules.contains(where: { $0.id == module.id }) else { return }
        module.isEnabled = settings.isModuleEnabled(id: module.id)
        modules.append(module)
        sortModules()
    }

    public func unregister(id: String) {
        if let index = modules.firstIndex(where: { $0.id == id }) {
            modules[index].stop()
            modules.remove(at: index)
        }
    }

    public func enabledModules() -> [any MorganizerModule] {
        modules.filter { settings.isModuleEnabled(id: $0.id) && $0.isEnabled }
    }

    /// Enabled modules that should appear as tabs in the expanded Island.
    public func islandModules() -> [any MorganizerModule] {
        enabledModules().filter { settings.isModuleShownInIsland(id: $0.id) }
    }

    public func module(id: String) -> (any MorganizerModule)? {
        modules.first { $0.id == id }
    }

    public func startAll() {
        for module in modules where settings.isModuleEnabled(id: module.id) {
            module.start()
        }
    }

    public func stopAll() {
        for module in modules {
            module.stop()
        }
    }

    public func applyModuleEnabledChange(id: String, enabled: Bool) {
        guard let module = module(id: id) else {
            objectWillChange.send()
            return
        }
        module.isEnabled = enabled
        if enabled {
            module.start()
        } else {
            module.stop()
        }
        objectWillChange.send()
    }

    private func sortModules() {
        modules.sort { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }
}