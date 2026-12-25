import ApplicationServices
import CoreGraphics
import Foundation

public protocol AccessibilityTrustChecking: AnyObject {
    var isTrusted: Bool { get }
    func promptIfNeeded() -> Bool
}

public protocol KeyboardLocking: AnyObject {
    var isLocking: Bool { get }
    func startLocking() -> Bool
    func stopLocking()
}

public final class SystemAccessibilityTrust: AccessibilityTrustChecking {
    public init() {}

    public var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    public func promptIfNeeded() -> Bool {
        if isTrusted { return true }
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}

/// Swallows keyboard events with a HID event tap. Mouse events pass through so the user can unlock.
public final class SystemKeyboardLock: KeyboardLocking {
    public private(set) var isLocking = false
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    public init() {}

    deinit {
        stopLocking()
    }

    public func startLocking() -> Bool {
        if isLocking { return true }
        let mask =
            (1 << CGEventType.keyDown.rawValue)
            | (1 << CGEventType.keyUp.rawValue)
            | (1 << CGEventType.flagsChanged.rawValue)
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let created = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: systemKeyboardLockCallback,
            userInfo: userInfo
        ) else {
            return false
        }
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, created, 0) else {
            CFMachPortInvalidate(created)
            return false
        }
        tap = created
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: created, enable: true)
        isLocking = true
        return true
    }

    public func stopLocking() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        isLocking = false
    }

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }
        switch type {
        case .keyDown, .keyUp, .flagsChanged:
            return nil
        default:
            return Unmanaged.passUnretained(event)
        }
    }
}

private func systemKeyboardLockCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    _ = proxy
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let lock = Unmanaged<SystemKeyboardLock>.fromOpaque(userInfo).takeUnretainedValue()
    return lock.handle(type: type, event: event)
}
