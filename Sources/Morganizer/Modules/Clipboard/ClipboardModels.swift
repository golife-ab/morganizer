import AppKit
import ApplicationServices
import Foundation
import ImageIO

struct ClipboardSource: Equatable, Codable {
    let name: String?
    let bundleID: String?
    let windowTitle: String?

    init(name: String?, bundleID: String?, windowTitle: String? = nil) {
        self.name = name
        self.bundleID = bundleID
        self.windowTitle = windowTitle
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        bundleID = try container.decodeIfPresent(String.self, forKey: .bundleID)
        windowTitle = try container.decodeIfPresent(String.self, forKey: .windowTitle)
    }

    static func frontmost() -> Self {
        capture(from: NSWorkspace.shared.frontmostApplication)
    }

    /// App identity only. Window titles are resolved later, when a clip is recorded.
    static func capture(from app: NSRunningApplication?) -> Self {
        Self(
            name: app?.localizedName,
            bundleID: app?.bundleIdentifier
        )
    }

    func attachingFocusedWindowTitle() -> ClipboardSource {
        let existing = windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !existing.isEmpty { return self }
        return ClipboardSource(
            name: name,
            bundleID: bundleID,
            windowTitle: Self.focusedWindowTitle(of: matchingApplication())
        )
    }

    /// Reads the focused window title only when Accessibility is already trusted.
    static func focusedWindowTitle(of app: NSRunningApplication?) -> String? {
        guard AXIsProcessTrusted(), let pid = app?.processIdentifier, pid > 0 else { return nil }
        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        var windowValue: AnyObject?
        let windowStatus = AXUIElementCopyAttributeValue(
            appElement,
            kAXFocusedWindowAttribute as CFString,
            &windowValue
        )
        guard windowStatus == .success, let windowValue else { return nil }
        guard CFGetTypeID(windowValue) == AXUIElementGetTypeID() else { return nil }
        let window = windowValue as! AXUIElement
        var titleValue: AnyObject?
        let titleStatus = AXUIElementCopyAttributeValue(
            window,
            kAXTitleAttribute as CFString,
            &titleValue
        )
        guard titleStatus == .success, let title = titleValue as? String else { return nil }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func matchingApplication() -> NSRunningApplication? {
        if let bundleID, !bundleID.isEmpty {
            if let front = NSWorkspace.shared.frontmostApplication,
               front.bundleIdentifier == bundleID {
                return front
            }
            return NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == bundleID }
        }
        return NSWorkspace.shared.frontmostApplication
    }
}

public enum ClipboardPayload: Equatable, Codable {
    case text(String, rtf: Data? = nil, html: Data? = nil)
    case image(Data, isPNG: Bool)
    case files([URL])

    var label: String {
        switch self {
        case let .text(value, _, _): return value
        case let .image(_, isPNG): return isPNG ? "PNG image" : "TIFF image"
        case let .files(urls): return urls.map(\.lastPathComponent).joined(separator: ", ")
        }
    }

    var plain: Self? {
        switch self {
        case let .text(value, _, _): return .text(value)
        case .image: return nil
        case let .files(urls): return .text(urls.map(\.path).joined(separator: "\n"))
        }
    }

    var byteCount: Int {
        switch self {
        case let .text(value, rtf, html): return value.utf8.count + (rtf?.count ?? 0) + (html?.count ?? 0)
        case let .image(data, _): return data.count
        case let .files(urls): return urls.reduce(0) { $0 + $1.absoluteString.utf8.count }
        }
    }

    func thumbnail(maxPixels: Int) -> CGImage? {
        guard case let .image(data, _) = self,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels
        ] as CFDictionary)
    }

    var imagePixelSize: (width: Int, height: Int)? {
        guard case let .image(data, _) = self else { return nil }
        return ClipboardImageMetrics.pixelSize(of: data)
    }

    var fileByteCount: Int? {
        guard case let .files(urls) = self, !urls.isEmpty else { return nil }
        var total = 0
        var found = false
        for url in urls {
            guard let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
                    ?? (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int)
            else { continue }
            total += size
            found = true
        }
        return found ? total : nil
    }
}

enum ClipboardImageMetrics {
    static func pixelSize(of data: Data) -> (width: Int, height: Int)? {
        if let source = CGImageSourceCreateWithData(data as CFData, nil),
           let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            let width = intProperty(properties[kCGImagePropertyPixelWidth])
            let height = intProperty(properties[kCGImagePropertyPixelHeight])
            if let width, let height, width > 0, height > 0 {
                return (width, height)
            }
        }
        guard let image = NSImage(data: data) else { return nil }
        for representation in image.representations {
            if representation.pixelsWide > 0, representation.pixelsHigh > 0 {
                return (representation.pixelsWide, representation.pixelsHigh)
            }
        }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        return (Int(size.width.rounded()), Int(size.height.rounded()))
    }

    private static func intProperty(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? NSNumber { return number.intValue }
        return nil
    }
}

public struct ClipboardEntry: Identifiable, Equatable, Codable {
    public let id: UUID
    let payload: ClipboardPayload
    let source: ClipboardSource
    public var text: String { payload.label }
    public let capturedAt: Date
    public var isPinned: Bool

    public init(id: UUID = UUID(), text: String, capturedAt: Date = Date(), isPinned: Bool = false) {
        self.id = id
        payload = .text(text)
        source = ClipboardSource(name: nil, bundleID: nil)
        self.capturedAt = capturedAt
        self.isPinned = isPinned
    }

    init(payload: ClipboardPayload, source: ClipboardSource) {
        id = UUID()
        self.payload = payload
        self.source = source
        capturedAt = Date()
        isPinned = false
    }
}

public enum ClipboardSkippedType {
    public static let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    public static let transient = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
    public static let autoGenerated = NSPasteboard.PasteboardType("org.nspasteboard.AutoGeneratedType")

    public static let all: [NSPasteboard.PasteboardType] = [
        concealed,
        transient,
        autoGenerated
    ]
}

public enum ClipboardHistoryLimits {
    public static let defaultMaxCount = 50
    public static let minimumCount = 5
    public static let maximumCount = 200
    static let maxItemBytes = 8 * 1024 * 1024
    static let maxTotalBytes = 64 * 1024 * 1024
}

public protocol PasteboardReading: AnyObject {
    var changeCount: Int { get }
    var types: [NSPasteboard.PasteboardType]? { get }
    func string(forType type: NSPasteboard.PasteboardType) -> String?
    func data(forType type: NSPasteboard.PasteboardType) -> Data?
    func fileURLs() -> [URL]
    func write(_ payload: ClipboardPayload) -> Bool
}

public enum PasteboardContentPolicy {
    public static func shouldSkip(types: [NSPasteboard.PasteboardType]?) -> Bool {
        guard let types, !types.isEmpty else { return true }
        let skipped = Set(ClipboardSkippedType.all)
        return types.contains { skipped.contains($0) || $0.rawValue.localizedCaseInsensitiveContains("password") }
    }

    static func capture(from pasteboard: PasteboardReading) -> ClipboardPayload? {
        guard let types = pasteboard.types, !shouldSkip(types: types) else { return nil }
        if types.contains(.fileURL) {
            let files = pasteboard.fileURLs().filter(\.isFileURL)
            return files.isEmpty ? nil : .files(files)
        }
        let limit = ClipboardHistoryLimits.maxItemBytes
        for type in [NSPasteboard.PasteboardType.png, .tiff] where types.contains(type) {
            if let data = pasteboard.data(forType: type), !data.isEmpty, data.count <= limit {
                return .image(data, isPNG: type == .png)
            }
        }
        let rtf = types.contains(.rtf) ? pasteboard.data(forType: .rtf) : nil
        let html = types.contains(.html) ? pasteboard.data(forType: .html) : nil
        var text = pasteboard.string(forType: .string)
        if text == nil, let rtf, rtf.count <= limit {
            text = NSAttributedString(rtf: rtf, documentAttributes: nil)?.string
        }
        guard let text, let value = normalized(text), value.utf8.count <= limit else { return nil }
        let original = ClipboardPayload.text(value, rtf: rtf, html: html)
        return original.byteCount <= limit ? original : .text(value)
    }

    public static func normalized(_ raw: String) -> String? {
        return raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : raw
    }
}

public final class SystemPasteboardReader: PasteboardReading {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int { pasteboard.changeCount }

    public var types: [NSPasteboard.PasteboardType]? {
        pasteboard.types
    }

    public func string(forType type: NSPasteboard.PasteboardType) -> String? {
        pasteboard.string(forType: type)
    }

    public func data(forType type: NSPasteboard.PasteboardType) -> Data? {
        pasteboard.data(forType: type)
    }

    public func fileURLs() -> [URL] {
        pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    }

    public func write(_ payload: ClipboardPayload) -> Bool {
        let item = NSPasteboardItem()
        switch payload {
        case let .text(value, rtf, html):
            guard item.setString(value, forType: .string) else { return false }
            if let rtf { item.setData(rtf, forType: .rtf) }
            if let html { item.setData(html, forType: .html) }
        case let .image(data, isPNG):
            guard item.setData(data, forType: isPNG ? .png : .tiff) else { return false }
        case let .files(urls):
            pasteboard.clearContents()
            return pasteboard.writeObjects(urls as [NSURL])
        }
        pasteboard.clearContents()
        return pasteboard.writeObjects([item])
    }
}