import AppKit
import Foundation

public protocol PlaybackAppRunning: Sendable {
    func isRunning(client: PlaybackClient) -> Bool
    func runningIdentifier(for client: PlaybackClient) -> String?
}

public extension PlaybackAppRunning {
    func runningIdentifier(for client: PlaybackClient) -> String? {
        isRunning(client: client) ? client.bundleIdentifier : nil
    }
}

public struct SystemPlaybackAppRunning: PlaybackAppRunning {
    public init() {}

    public func isRunning(client: PlaybackClient) -> Bool {
        runningIdentifier(for: client) != nil
    }

    public func runningIdentifier(for client: PlaybackClient) -> String? {
        if client == .streaming { return Self.streamingIdentifier }
        let id = client.bundleIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty ? nil : id
    }

    // Only target a running client that declares the scripting vocabulary we use.
    static var streamingIdentifier: String? {
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let id = app.bundleIdentifier, id.hasSuffix(".client"),
                  let url = app.bundleURL, let bundle = Bundle(url: url),
                  let resource = bundle.urls(forResourcesWithExtension: "sdef", subdirectory: nil)?.first,
                  let dictionary = try? String(contentsOf: resource, encoding: .utf8),
                  supportsPlayback(id: id, dictionary: dictionary) else { continue }
            return id
        }
        return nil
    }

    static func supportsPlayback(id: String, dictionary: String) -> Bool {
        id.wholeMatch(of: #/[A-Za-z0-9.-]+/#) != nil &&
            ["current track", "player state", "next track", "previous track"].allSatisfy {
                dictionary.contains("name=\"\($0)\"")
            }
    }
}