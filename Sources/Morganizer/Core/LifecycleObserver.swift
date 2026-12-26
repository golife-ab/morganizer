import AppKit
import Foundation

/// Sleep, lock, and session events that suspend periodic background work.
public enum LifecycleEvent: Equatable {
    case screensDidSleep
    case screensDidWake
    case systemWillSleep
    case systemDidWake
    case sessionDidResignActive
    case sessionDidBecomeActive
    case screenDidLock
    case screenDidUnlock
}

/// Clients pause timers or listeners while the session is inactive, then refresh once on resume.
public protocol LifecycleClient: AnyObject {
    func lifecycleDidBecomeInactive()
    func lifecycleDidBecomeActive()
}

/// Shared display-sleep, system-sleep, screen-lock, and session observer.
/// Modules register as `LifecycleClient`s; `RepeatingTimer` already does this for periodic work.
public final class LifecycleObserver {
    public static let shared = LifecycleObserver()

    public static let screenLockedNotification = Notification.Name("com.apple.screenIsLocked")
    public static let screenUnlockedNotification = Notification.Name("com.apple.screenIsUnlocked")

    public private(set) var isActive = true

    private var reasons: Set<InactiveReason> = []
    private var clients: [ObjectIdentifier: WeakClient] = [:]
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var isObserving = false

    public init() {}

    public func start() {
        guard !isObserving else { return }
        isObserving = true
        let workspace = NSWorkspace.shared.notificationCenter
        workspaceObservers = [
            observe(workspace, NSWorkspace.screensDidSleepNotification, .screensDidSleep),
            observe(workspace, NSWorkspace.screensDidWakeNotification, .screensDidWake),
            observe(workspace, NSWorkspace.willSleepNotification, .systemWillSleep),
            observe(workspace, NSWorkspace.didWakeNotification, .systemDidWake),
            observe(workspace, NSWorkspace.sessionDidResignActiveNotification, .sessionDidResignActive),
            observe(workspace, NSWorkspace.sessionDidBecomeActiveNotification, .sessionDidBecomeActive)
        ]
        let distributed = DistributedNotificationCenter.default()
        distributedObservers = [
            observe(distributed, Self.screenLockedNotification, .screenDidLock),
            observe(distributed, Self.screenUnlockedNotification, .screenDidUnlock)
        ]
    }

    public func stop() {
        let workspace = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            workspace.removeObserver(observer)
        }
        workspaceObservers = []
        let distributed = DistributedNotificationCenter.default()
        for observer in distributedObservers {
            distributed.removeObserver(observer)
        }
        distributedObservers = []
        isObserving = false
    }

    public func addClient(_ client: LifecycleClient) {
        pruneClients()
        clients[ObjectIdentifier(client)] = WeakClient(client)
        if !isActive {
            client.lifecycleDidBecomeInactive()
        }
    }

    public func removeClient(_ client: LifecycleClient) {
        clients.removeValue(forKey: ObjectIdentifier(client))
    }

    public func handle(_ event: LifecycleEvent) {
        switch event {
        case .screensDidSleep:
            set(.screensAsleep, inactive: true)
        case .screensDidWake:
            set(.screensAsleep, inactive: false)
        case .systemWillSleep:
            set(.systemSleep, inactive: true)
        case .systemDidWake:
            set(.systemSleep, inactive: false)
        case .sessionDidResignActive:
            set(.sessionInactive, inactive: true)
        case .sessionDidBecomeActive:
            set(.sessionInactive, inactive: false)
        case .screenDidLock:
            set(.screenLocked, inactive: true)
        case .screenDidUnlock:
            set(.screenLocked, inactive: false)
        }
    }

    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        _ event: LifecycleEvent
    ) -> NSObjectProtocol {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            self?.handle(event)
        }
    }

    private func set(_ reason: InactiveReason, inactive: Bool) {
        if inactive {
            reasons.insert(reason)
        } else {
            reasons.remove(reason)
        }
        let shouldBeActive = reasons.isEmpty
        guard shouldBeActive != isActive else { return }
        isActive = shouldBeActive
        notifyClients()
    }

    private func notifyClients() {
        pruneClients()
        let snapshot = clients.values.compactMap(\.client)
        if isActive {
            for client in snapshot {
                client.lifecycleDidBecomeActive()
            }
        } else {
            for client in snapshot {
                client.lifecycleDidBecomeInactive()
            }
        }
    }

    private func pruneClients() {
        clients = clients.filter { $0.value.client != nil }
    }
}

private enum InactiveReason: Hashable {
    case screensAsleep
    case systemSleep
    case sessionInactive
    case screenLocked
}

private final class WeakClient {
    weak var client: LifecycleClient?

    init(_ client: LifecycleClient) {
        self.client = client
    }
}
