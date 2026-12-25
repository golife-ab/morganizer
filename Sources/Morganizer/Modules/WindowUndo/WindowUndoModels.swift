import Foundation

public enum ClosedItemKind: String, Equatable, Codable, Sendable {
    case window
    case application
}

public struct ClosedWindowEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let appName: String
    public let bundleIdentifier: String
    public let windowTitle: String
    public let documentURL: URL?
    public let processIdentifier: Int32
    public let kind: ClosedItemKind
    public let closedAt: Date

    public init(
        id: UUID = UUID(),
        appName: String,
        bundleIdentifier: String,
        windowTitle: String,
        documentURL: URL? = nil,
        processIdentifier: Int32 = 0,
        kind: ClosedItemKind,
        closedAt: Date = Date()
    ) {
        self.id = id
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.windowTitle = windowTitle
        self.documentURL = documentURL
        self.processIdentifier = processIdentifier
        self.kind = kind
        self.closedAt = closedAt
    }

    public var displayTitle: String {
        let trimmed = windowTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if let documentURL {
            return documentURL.lastPathComponent
        }
        return kind == .application ? "Application" : "Window"
    }
}

public struct WindowUndoCapture: Equatable, Sendable {
    public var appName: String
    public var bundleIdentifier: String
    public var windowTitle: String
    public var documentPath: String?
    public var processIdentifier: Int32
    public var kind: ClosedItemKind

    public init(
        appName: String,
        bundleIdentifier: String,
        windowTitle: String,
        documentPath: String? = nil,
        processIdentifier: Int32 = 0,
        kind: ClosedItemKind
    ) {
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.windowTitle = windowTitle
        self.documentPath = documentPath
        self.processIdentifier = processIdentifier
        self.kind = kind
    }

    public var documentURL: URL? {
        WindowUndoDocumentURL.parse(documentPath)
    }
}

public enum WindowUndoHistoryLimits {
    public static let maximumCount = 20
}

public enum WindowUndoDocumentURL {
    public static func parse(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("file:"), let url = URL(string: trimmed) {
            return url
        }
        if trimmed.hasPrefix("/") {
            return URL(fileURLWithPath: trimmed)
        }
        return URL(string: trimmed)
    }
}

public enum WindowUndoFormatting {
    public static func relativeTimestamp(from date: Date, now: Date = Date()) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

public enum WindowUndoShortcut {
    public static let displayLabel = "⌃⌥Z"
}
