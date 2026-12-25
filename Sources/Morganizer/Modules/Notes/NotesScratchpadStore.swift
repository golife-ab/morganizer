import Foundation

/// Persists scratchpad text under Application Support (`notes/scratchpad.txt`).
public protocol NotesScratchpadStoring: AnyObject {
    func loadText() -> String
    func saveText(_ text: String)
}

public final class FileNotesScratchpadStore: NotesScratchpadStoring {
    private let fileURL: URL
    private let fileManager: FileManager
    private let ioQueue = DispatchQueue(label: "se.golife.morganizer.notes.io", qos: .utility)

    public init(fileManager: FileManager = .default, directoryURL: URL? = nil) {
        self.fileManager = fileManager
        if let directoryURL {
            fileURL = directoryURL.appendingPathComponent("scratchpad.txt", isDirectory: false)
        } else {
            let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            let folder = base
                .appendingPathComponent("se.golife.morganizer", isDirectory: true)
                .appendingPathComponent("notes", isDirectory: true)
            fileURL = folder.appendingPathComponent("scratchpad.txt", isDirectory: false)
        }
    }

    public func loadText() -> String {
        ioQueue.sync {
            ensureParentDirectory()
            guard fileManager.fileExists(atPath: fileURL.path) else { return "" }
            return (try? String(contentsOf: fileURL, encoding: .utf8)) ?? ""
        }
    }

    public func saveText(_ text: String) {
        ioQueue.sync {
            ensureParentDirectory()
            try? text.write(to: fileURL, atomically: true, encoding: .utf8)
        }
    }

    private func ensureParentDirectory() {
        let parent = fileURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: parent.path) {
            try? fileManager.createDirectory(at: parent, withIntermediateDirectories: true)
        }
    }
}