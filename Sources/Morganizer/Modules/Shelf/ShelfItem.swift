import Foundation

struct ShelfItem: Identifiable, Codable, Equatable {
    let id: UUID
    /// Original filename as dropped (used on disk under the item storage directory).
    var displayName: String

    init(id: UUID = UUID(), displayName: String) {
        self.id = id
        self.displayName = displayName
    }
}

struct ShelfManifest: Codable, Equatable {
    var items: [ShelfItem]

    init(items: [ShelfItem] = []) {
        self.items = items
    }
}