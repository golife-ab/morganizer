import AppKit
import Foundation

enum ClipboardPresentation {
    static func byteSize(_ bytes: Int) -> String {
        let value = max(0, bytes)
        if value < 1024 {
            return "\(value) B"
        }
        let kilobytes = Double(value) / 1024
        if kilobytes < 1024 {
            return String(format: "%.2f KB", kilobytes)
        }
        return String(format: "%.2f MB", kilobytes / 1024)
    }

    static func resolution(width: Int, height: Int) -> String {
        "\(width)×\(height)"
    }

    static func sourceName(_ source: ClipboardSource) -> String {
        let trimmed = source.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Unknown source" : trimmed
    }

    static func sourceWindowDetail(_ source: ClipboardSource) -> String? {
        let trimmed = source.windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : "(\(trimmed))"
    }

    static func sourceLabel(name: String?, windowTitle: String?) -> String {
        sourceLabel(ClipboardSource(name: name, bundleID: nil, windowTitle: windowTitle))
    }

    static func sourceLabel(_ source: ClipboardSource) -> String {
        let name = sourceName(source)
        if let detail = sourceWindowDetail(source) {
            return "\(name) \(detail)"
        }
        return name
    }

    static func timestamp(
        _ date: Date,
        now: Date = Date(),
        calendar: Calendar = .current,
        locale: Locale = Locale(identifier: "en_GB")
    ) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        if calendar.isDate(date, inSameDayAs: now) {
            formatter.dateFormat = "HH:mm"
        } else {
            formatter.dateStyle = .short
            formatter.timeStyle = .none
        }
        return formatter.string(from: date)
    }

    static func applicationIcon(for source: ClipboardSource) -> NSImage? {
        guard let bundleID = source.bundleID, !bundleID.isEmpty,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        else { return nil }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 20, height: 20)
        return icon
    }
}
