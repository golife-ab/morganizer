import AppKit
import Foundation

public protocol PlaybackAppRunning: Sendable {
    func isRunning(client: PlaybackClient) -> Bool
}

public struct SystemPlaybackAppRunning: PlaybackAppRunning {
    public init() {}

    public func isRunning(client: PlaybackClient) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: client.bundleIdentifier).isEmpty
    }
}