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

public final class SystemPlaybackAppRunning: PlaybackAppRunning, @unchecked Sendable {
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
        StreamingAppCache.shared.identifier()
    }

    static func supportsPlayback(id: String, dictionary: String) -> Bool {
        id.wholeMatch(of: #/[A-Za-z0-9.-]+/#) != nil &&
            ["current track", "player state", "next track", "previous track"].allSatisfy {
                dictionary.contains("name=\"\($0)\"")
            }
    }

    static var streamingDiscoveryCount: Int {
        StreamingAppCache.shared.discoveryCount
    }

    static func resetStreamingCacheForTests() {
        StreamingAppCache.shared.reset()
    }
}

/// Caches the streaming `.sdef` scan until a regular app launches or terminates.
private final class StreamingAppCache: @unchecked Sendable {
    static let shared = StreamingAppCache()

    private let lock = NSLock()
    private var cachedIdentifier: String??
    private var observers: [NSObjectProtocol] = []
    private(set) var discoveryCount = 0

    private init() {
        let center = NSWorkspace.shared.notificationCenter
        let invalidate: (Notification) -> Void = { [weak self] _ in
            self?.invalidate()
        }
        observers = [
            center.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification,
                object: nil,
                queue: nil,
                using: invalidate
            ),
            center.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: nil,
                using: invalidate
            )
        ]
    }

    func identifier() -> String? {
        lock.lock()
        if let cachedIdentifier {
            let value = cachedIdentifier
            lock.unlock()
            if let value, NSRunningApplication.runningApplications(withBundleIdentifier: value).isEmpty {
                invalidate()
                return identifier()
            }
            return value
        }
        lock.unlock()

        let found = discover()
        lock.lock()
        cachedIdentifier = .some(found)
        lock.unlock()
        return found
    }

    func reset() {
        lock.lock()
        cachedIdentifier = nil
        discoveryCount = 0
        lock.unlock()
    }

    private func invalidate() {
        lock.lock()
        cachedIdentifier = nil
        lock.unlock()
    }

    private func discover() -> String? {
        lock.lock()
        discoveryCount += 1
        lock.unlock()
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let id = app.bundleIdentifier, id.hasSuffix(".client"),
                  let url = app.bundleURL, let bundle = Bundle(url: url),
                  let resource = bundle.urls(forResourcesWithExtension: "sdef", subdirectory: nil)?.first,
                  let dictionary = try? String(contentsOf: resource, encoding: .utf8),
                  SystemPlaybackAppRunning.supportsPlayback(id: id, dictionary: dictionary) else { continue }
            return id
        }
        return nil
    }
}
