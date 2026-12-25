import Foundation

enum ShelfPersistenceError: Error {
    case copyFailed
    case missingFile
}

final class ShelfPersistence {
    private let fileManager: FileManager
    private let shelfRootURL: URL
    private let manifestURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(fileManager: FileManager = .default, shelfRootURL: URL? = nil) {
        self.fileManager = fileManager
        if let shelfRootURL {
            self.shelfRootURL = shelfRootURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.shelfRootURL = appSupport
                .appendingPathComponent("se.golife.morganizer", isDirectory: true)
                .appendingPathComponent("shelf", isDirectory: true)
        }
        manifestURL = self.shelfRootURL.appendingPathComponent("manifest.json", isDirectory: false)
        encoder.outputFormatting = [.sortedKeys]
    }

    func ensureStorageDirectory() throws {
        try fileManager.createDirectory(at: shelfRootURL, withIntermediateDirectories: true)
    }

    func loadManifest() throws -> ShelfManifest {
        try ensureStorageDirectory()
        guard fileManager.fileExists(atPath: manifestURL.path) else {
            return ShelfManifest()
        }
        let data = try Data(contentsOf: manifestURL)
        return try decoder.decode(ShelfManifest.self, from: data)
    }

    func saveManifest(_ manifest: ShelfManifest) throws {
        try ensureStorageDirectory()
        let data = try encoder.encode(manifest)
        try data.write(to: manifestURL, options: .atomic)
    }

    func itemDirectoryURL(for item: ShelfItem) -> URL {
        shelfRootURL.appendingPathComponent(item.id.uuidString, isDirectory: true)
    }

    func fileURL(for item: ShelfItem) -> URL {
        itemDirectoryURL(for: item).appendingPathComponent(item.displayName, isDirectory: false)
    }

    func importFile(from sourceURL: URL, into manifest: inout ShelfManifest) throws -> ShelfItem {
        try ensureStorageDirectory()
        let id = UUID()
        let originalName = sourceURL.lastPathComponent
        let item = ShelfItem(id: id, displayName: originalName)
        let itemDirectory = itemDirectoryURL(for: item)
        try fileManager.createDirectory(at: itemDirectory, withIntermediateDirectories: true)
        let destination = fileURL(for: item)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: sourceURL, to: destination)
        manifest.items.append(item)
        return item
    }

    func removeItem(_ item: ShelfItem, from manifest: inout ShelfManifest) throws {
        try removeItemStorage(item)
        manifest.items.removeAll { $0.id == item.id }
    }

    func clearAll(manifest: inout ShelfManifest) throws {
        for item in manifest.items {
            try removeItemStorage(item)
        }
        manifest.items = []
        try saveManifest(manifest)
    }

    private func removeItemStorage(_ item: ShelfItem) throws {
        let directory = itemDirectoryURL(for: item)
        guard fileManager.fileExists(atPath: directory.path) else { return }
        try fileManager.removeItem(at: directory)
    }
}