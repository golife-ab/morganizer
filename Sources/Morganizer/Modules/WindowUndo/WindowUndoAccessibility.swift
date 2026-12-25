import AppKit
import ApplicationServices
import Foundation

/// Observes `AXWindow` lifetime with `AXObserver` and caches titles before destroy.
final class WindowUndoAccessibilityMonitor {
    private var onWindowClosed: ((WindowUndoCapture) -> Void)?
    private var sessions: [pid_t: AppObservationSession] = [:]
    private let ownBundleIdentifier: String

    init(ownBundleIdentifier: String = Bundle.main.bundleIdentifier ?? "se.golife.morganizer") {
        self.ownBundleIdentifier = ownBundleIdentifier
    }

    func start(onWindowClosed: @escaping (WindowUndoCapture) -> Void) {
        stop()
        self.onWindowClosed = onWindowClosed
    }

    func stop() {
        for pid in Array(sessions.keys) {
            detach(pid: pid)
        }
        onWindowClosed = nil
    }

    func attach(to app: NSRunningApplication) {
        guard AXIsProcessTrusted() else { return }
        guard app.activationPolicy == .regular else { return }
        guard let bundle = app.bundleIdentifier, bundle != ownBundleIdentifier else { return }
        let pid = app.processIdentifier
        guard pid > 0, sessions[pid] == nil else { return }

        var observer: AXObserver?
        let created = AXObserverCreate(pid, windowUndoAXCallback, &observer)
        guard created == .success, let observer else { return }

        let session = AppObservationSession(
            pid: pid,
            appName: app.localizedName ?? bundle,
            bundleIdentifier: bundle,
            observer: observer
        )
        sessions[pid] = session

        let appElement = AXUIElementCreateApplication(pid)
        session.appElement = appElement
        addNotification(session, element: appElement, name: kAXWindowCreatedNotification as CFString)
        addNotification(session, element: appElement, name: kAXFocusedWindowChangedNotification as CFString)

        CFRunLoopAddSource(
            CFRunLoopGetMain(),
            AXObserverGetRunLoopSource(observer),
            .defaultMode
        )
        refreshWindows(session)
    }

    func detach(pid: pid_t) {
        guard let session = sessions.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(
            CFRunLoopGetMain(),
            AXObserverGetRunLoopSource(session.observer),
            .defaultMode
        )
    }

    fileprivate func handle(element: AXUIElement, notification: String, pid: pid_t) {
        guard let session = sessions[pid] else { return }
        switch notification {
        case kAXWindowCreatedNotification, kAXFocusedWindowChangedNotification:
            refreshWindows(session)
            cacheWindow(element, session: session)
        case kAXUIElementDestroyedNotification:
            recordDestroyedWindow(element, session: session)
        default:
            break
        }
    }

    private func refreshWindows(_ session: AppObservationSession) {
        guard let appElement = session.appElement else { return }
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value)
        guard result == .success, let windows = value as? [AXUIElement] else { return }
        for window in windows {
            cacheWindow(window, session: session)
            addNotification(session, element: window, name: kAXUIElementDestroyedNotification as CFString)
        }
    }

    private func cacheWindow(_ window: AXUIElement, session: AppObservationSession) {
        guard isWindow(window) else { return }
        let hash = CFHash(window)
        let title = stringAttribute(window, kAXTitleAttribute as CFString) ?? ""
        let document = documentPath(from: window)
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, document == nil {
            return
        }
        session.windows[hash] = CachedWindow(title: title, documentPath: document)
    }

    private func recordDestroyedWindow(_ window: AXUIElement, session: AppObservationSession) {
        let hash = CFHash(window)
        let cached = session.windows.removeValue(forKey: hash)
        let title = cached?.title ?? stringAttribute(window, kAXTitleAttribute as CFString) ?? ""
        let document = cached?.documentPath ?? documentPath(from: window)
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, document == nil {
            return
        }
        onWindowClosed?(
            WindowUndoCapture(
                appName: session.appName,
                bundleIdentifier: session.bundleIdentifier,
                windowTitle: title,
                documentPath: document,
                processIdentifier: session.pid,
                kind: .window
            )
        )
    }

    private func addNotification(_ session: AppObservationSession, element: AXUIElement, name: CFString) {
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        AXObserverAddNotification(session.observer, element, name, refcon)
    }

    private func isWindow(_ element: AXUIElement) -> Bool {
        stringAttribute(element, kAXRoleAttribute as CFString) == kAXWindowRole
    }

    private func stringAttribute(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success else { return nil }
        return value as? String
    }

    private func documentPath(from window: AXUIElement) -> String? {
        var value: AnyObject?
        let result = AXUIElementCopyAttributeValue(window, kAXDocumentAttribute as CFString, &value)
        guard result == .success, let value else { return nil }
        if let url = value as? URL {
            return url.isFileURL ? url.path : url.absoluteString
        }
        if let string = value as? String {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        return nil
    }
}

private final class AppObservationSession {
    let pid: pid_t
    let appName: String
    let bundleIdentifier: String
    let observer: AXObserver
    var appElement: AXUIElement?
    var windows: [CFHashCode: CachedWindow] = [:]

    init(pid: pid_t, appName: String, bundleIdentifier: String, observer: AXObserver) {
        self.pid = pid
        self.appName = appName
        self.bundleIdentifier = bundleIdentifier
        self.observer = observer
    }
}

private struct CachedWindow {
    var title: String
    var documentPath: String?
}

private func windowUndoAXCallback(
    observer: AXObserver,
    element: AXUIElement,
    notification: CFString,
    refcon: UnsafeMutableRawPointer?
) {
    guard let refcon else { return }
    let monitor = Unmanaged<WindowUndoAccessibilityMonitor>.fromOpaque(refcon).takeUnretainedValue()
    var pid: pid_t = 0
    AXUIElementGetPid(element, &pid)
    monitor.handle(element: element, notification: notification as String, pid: pid)
}
