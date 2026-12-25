import AppKit
import SwiftUI
import Observation


// MARK: - Media

@MainActor @Observable
final class MediaModel {
    static let shared = MediaModel()

    var active = false
    var playing = false
    var title = ""
    var artist = ""
    var album = ""
    var bundleID = ""
    var appName = "Media"
    var appIcon: NSImage?
    var artwork: NSImage?
    /// Browsers often send their own logo when a page has no picture.
    var artworkIsIcon = false
    var accent = Color.white
    var accentNS = NSColor.white
    var duration: Double = 0
    var elapsedBase: Double = 0
    var stamp = Date()
    var rate: Double = 0
    var canSkip = true
    var supportsSkip15 = false
    var error: String?
    var trackKey = ""

    func elapsed(at date: Date = Date()) -> Double {
        let delta = rate > 0 ? date.timeIntervalSince(stamp) * rate : 0
        let value = elapsedBase + delta
        return max(0, duration > 0 ? min(value, duration) : value)
    }

    func scrub(to seconds: Double) {
        elapsedBase = seconds; stamp = Date()
        MediaEngine.shared.seek(to: seconds)
    }

    func openApp() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }

    var displayTitle: String { title.isEmpty ? "Now Playing" : title }
    var displayArtist: String { artist.isEmpty ? appName : artist }
}

