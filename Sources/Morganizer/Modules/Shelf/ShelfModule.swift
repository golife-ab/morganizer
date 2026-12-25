import Foundation
import SwiftUI
import UniformTypeIdentifiers

public final class ShelfModule: MorganizerModule {
    public let id = "shelf"
    public let title = "Shelf"
    public let systemImage = "tray.and.arrow.down"
    @Published public var isEnabled = true
    @Published private(set) var items: [ShelfItem] = []
    @Published var isDropTargeted = false
    public var showsCompactLiveActivity: Bool { isDropTargeted }
    public var compactLiveActivityRank: Int { 50 }

    private let persistence: ShelfPersistence
    private let quickLook = ShelfQuickLookPresenter()
    private let workQueue = DispatchQueue(label: "se.golife.morganizer.shelf.work", qos: .utility)
    private let stateLock = NSLock()
    private var loadGeneration = 0

    public init() {
        persistence = ShelfPersistence()
    }

    init(persistence: ShelfPersistence) {
        self.persistence = persistence
    }

    public func start() {
        workQueue.async { [weak self] in
            self?.reloadFromDisk()
        }
    }

    public func stop() {
        stateLock.lock()
        loadGeneration += 1
        stateLock.unlock()
        quickLook.close()
    }

    public func compactContent() -> some View {
        ShelfCompactView(module: self)
    }

    public func expandedContent() -> some View {
        ShelfExpandedView(module: self)
    }

    public func settingsContent() -> some View {
        ShelfSettingsView()
    }

    public func setCompactDropTargeted(_ targeted: Bool) {
        isDropTargeted = targeted
    }

    public func acceptCompactDrop(providers: [NSItemProvider]) -> Bool {
        acceptDrop(providers: providers)
        return true
    }

    func url(for item: ShelfItem) -> URL {
        persistence.fileURL(for: item)
    }

    func acceptDrop(providers: [NSItemProvider]) {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return }

        for provider in fileProviders {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { [weak self] item, _ in
                guard let self else { return }
                let rawURL: URL?
                if let url = item as? URL {
                    rawURL = url
                } else if let data = item as? Data {
                    rawURL = URL(dataRepresentation: data, relativeTo: nil)
                } else {
                    rawURL = nil
                }
                guard let url = rawURL else { return }
                self.enqueueImport(from: url)
            }
        }
    }

    func removeItem(id: UUID) {
        workQueue.async { [weak self] in
            guard let self else { return }
            do {
                var manifest = try self.persistence.loadManifest()
                guard let item = manifest.items.first(where: { $0.id == id }) else { return }
                try self.persistence.removeItem(item, from: &manifest)
                try self.persistence.saveManifest(manifest)
                self.publishItems(manifest.items)
            } catch {
                return
            }
        }
    }

    func clearAll() {
        workQueue.async { [weak self] in
            guard let self else { return }
            do {
                var manifest = try self.persistence.loadManifest()
                try self.persistence.clearAll(manifest: &manifest)
                self.publishItems([])
            } catch {
                return
            }
        }
    }

    func quickLook(item: ShelfItem) {
        let url = persistence.fileURL(for: item)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.quickLook.preview(url: url)
        }
    }

    private func enqueueImport(from url: URL) {
        workQueue.async { [weak self] in
            guard let self else { return }
            do {
                var manifest = try self.persistence.loadManifest()
                _ = try self.persistence.importFile(from: url, into: &manifest)
                try self.persistence.saveManifest(manifest)
                self.publishItems(manifest.items)
            } catch {
                return
            }
        }
    }

    private func reloadFromDisk() {
        stateLock.lock()
        let generation = loadGeneration
        stateLock.unlock()
        do {
            let manifest = try persistence.loadManifest()
            publishItems(manifest.items, generation: generation)
        } catch {
            publishItems([], generation: generation)
        }
    }

    private func publishItems(_ newItems: [ShelfItem], generation: Int? = nil) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if let generation {
                self.stateLock.lock()
                let current = self.loadGeneration
                self.stateLock.unlock()
                guard generation == current else { return }
            }
            self.items = newItems.sorted {
                $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
            }
        }
    }
}