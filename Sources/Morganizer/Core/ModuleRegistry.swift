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
        settings.islandModuleOrderChanged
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
        let visible = enabledModules().filter { settings.preferredShowInIsland(id: $0.id) }
        var unsorted = Dictionary(uniqueKeysWithValues: visible.map { ($0.id, $0) })
        let ordered = settings.islandModuleOrder.compactMap { unsorted.removeValue(forKey: $0) }
        return ordered + visible.filter { unsorted[$0.id] != nil }
    }

    public func moveIslandModule(id draggedID: String, toIndex targetIndex: Int) {
        var visibleIDs = islandModules().map(\.id)
        guard let fromIndex = visibleIDs.firstIndex(of: draggedID) else { return }
        let toIndex = min(max(targetIndex, 0), visibleIDs.count - 1)
        guard fromIndex != toIndex else { return }

        visibleIDs.remove(at: fromIndex)
        visibleIDs.insert(draggedID, at: toIndex)

        let savedOrder = settings.islandModuleOrder
        let savedIDs = Set(savedOrder)
        let fullOrder = savedOrder + modules.map(\.id).filter { !savedIDs.contains($0) }
        let visibleSet = Set(visibleIDs)
        var reordered = visibleIDs.makeIterator()
        settings.islandModuleOrder = fullOrder.map { id in
            visibleSet.contains(id) ? (reordered.next() ?? id) : id
        }
    }

    public func module(id: String) -> (any MorganizerModule)? {
        modules.first { $0.id == id }
    }

    func shortcutConflictTitle(for shortcut: KeyboardShortcut) -> String? {
        for case let provider as ShortcutConflictProviding in modules {
            if let title = provider.shortcutConflictTitle(for: shortcut) {
                return title
            }
        }
        return nil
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
