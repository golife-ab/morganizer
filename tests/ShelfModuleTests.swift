import Combine
import SwiftUI
import XCTest
@testable import MorganizerLib

final class ShelfPersistenceTests: XCTestCase {
    private var tempRoot: URL!
    private var persistence: ShelfPersistence!

    override func setUpWithError() throws {
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("shelf-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        persistence = ShelfPersistence(fileManager: .default, shelfRootURL: tempRoot)
    }

    override func tearDownWithError() throws {
        if let tempRoot {
            try? FileManager.default.removeItem(at: tempRoot)
        }
    }

    func testDroppedFileURLImportsIntoShelf() throws {
        let source = tempRoot.appendingPathComponent("drop.txt")
        try Data("shelf".utf8).write(to: source)
        let module = ShelfModule(persistence: persistence)
        let imported = expectation(description: "dropped file published")
        let subscription = module.$items.dropFirst().sink { items in
            XCTAssertEqual(items.map(\.displayName), ["drop.txt"])
            imported.fulfill()
        }
        defer { subscription.cancel() }
        module.acceptDrop(providers: [NSItemProvider(object: source as NSURL)])
        wait(for: [imported], timeout: 2)
    }

    func testImportRemoveAndReload() throws {
        let source = tempRoot.appendingPathComponent("source.txt")
        try Data("hello shelf".utf8).write(to: source)

        var manifest = ShelfManifest()
        let item = try persistence.importFile(from: source, into: &manifest)
        try persistence.saveManifest(manifest)

        let loaded = try persistence.loadManifest()
        XCTAssertEqual(loaded.items.count, 1)
        XCTAssertEqual(loaded.items.first?.displayName, "source.txt")

        let storedURL = persistence.fileURL(for: item)
        XCTAssertTrue(FileManager.default.fileExists(atPath: storedURL.path))
        XCTAssertEqual(storedURL.lastPathComponent, "source.txt")
        XCTAssertEqual(storedURL.deletingLastPathComponent().lastPathComponent, item.id.uuidString)

        var updated = loaded
        try persistence.removeItem(item, from: &updated)
        try persistence.saveManifest(updated)

        let afterRemove = try persistence.loadManifest()
        XCTAssertTrue(afterRemove.items.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: storedURL.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: persistence.itemDirectoryURL(for: item).path))
    }

    func testClearAllRemovesFiles() throws {
        let importsDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("shelf-import-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: importsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: importsDir) }

        let sourceA = importsDir.appendingPathComponent("a.bin")
        let sourceB = importsDir.appendingPathComponent("b.bin")
        try Data([0x01]).write(to: sourceA)
        try Data([0x02]).write(to: sourceB)

        var manifest = ShelfManifest()
        let itemA = try persistence.importFile(from: sourceA, into: &manifest)
        let itemB = try persistence.importFile(from: sourceB, into: &manifest)
        try persistence.saveManifest(manifest)

        var loaded = try persistence.loadManifest()
        XCTAssertEqual(loaded.items.count, 2)

        try persistence.clearAll(manifest: &loaded)
        let cleared = try persistence.loadManifest()
        XCTAssertTrue(cleared.items.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: persistence.fileURL(for: itemA).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: persistence.fileURL(for: itemA).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: persistence.fileURL(for: itemB).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: persistence.itemDirectoryURL(for: itemA).path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: persistence.itemDirectoryURL(for: itemB).path))
    }
}

final class ShelfModuleTests: XCTestCase {
    func testStartStopLifecycle() {
        let suite = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("shelf-mod-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: suite, withIntermediateDirectories: true)
        let module = ShelfModule(persistence: ShelfPersistence(shelfRootURL: suite))
        module.start()
        module.stop()
        XCTAssertEqual(module.id, "shelf")
        XCTAssertEqual(module.title, "Shelf")
        try? FileManager.default.removeItem(at: suite)
    }

    func testLoadPublishesItemsOnMain() {
        let suite = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("shelf-mod-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: suite, withIntermediateDirectories: true)
        let persistence = ShelfPersistence(shelfRootURL: suite)
        let source = suite.appendingPathComponent("note.txt")
        try? Data("data".utf8).write(to: source)
        var manifest = ShelfManifest()
        XCTAssertNoThrow(try persistence.importFile(from: source, into: &manifest))
        XCTAssertNoThrow(try persistence.saveManifest(manifest))

        let module = ShelfModule(persistence: persistence)
        let done = expectation(description: "items loaded")
        module.start()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            XCTAssertEqual(module.items.count, 1)
            XCTAssertEqual(module.items.first?.displayName, "note.txt")
            done.fulfill()
        }
        wait(for: [done], timeout: 2)
        module.stop()
        try? FileManager.default.removeItem(at: suite)
    }

    func testConformsToModuleContract() {
        let module = ShelfModule(persistence: ShelfPersistence(shelfRootURL: FileManager.default.temporaryDirectory))
        _ = module.compactContent()
        _ = module.expandedContent()
        _ = module.settingsContent()
    }

    func testLiveCompactActivityWhileDropTargeted() {
        let module = ShelfModule(persistence: ShelfPersistence(shelfRootURL: FileManager.default.temporaryDirectory))
        XCTAssertFalse(module.showsCompactLiveActivity)
        module.setCompactDropTargeted(true)
        XCTAssertTrue(module.showsCompactLiveActivity)
        module.setCompactDropTargeted(false)
        XCTAssertFalse(module.showsCompactLiveActivity)
    }
}