import Carbon
import Foundation

public enum WindowControlAction: Equatable, Sendable {
    case moveToNextDisplay
    case forceSixteenNine
    case center
}

public protocol WindowControlHotkeyRegistering: AnyObject {
    var onAction: ((WindowControlAction) -> Void)? { get set }
    func register()
    func unregister()
}

/// Module-local Carbon hotkeys for window control. Distinct from `MRGZ`, `MRCB`, and `WUND`.
public final class WindowControlCarbonHotkey: WindowControlHotkeyRegistering {
    public static let signature: OSType = 0x5743_544C // WCTL
    public static let moveID: UInt32 = 1
    public static let sixteenNineID: UInt32 = 2
    public static let centerID: UInt32 = 3

    public var onAction: ((WindowControlAction) -> Void)?

    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?

    public init() {}

    deinit {
        unregister()
    }

    public func register() {
        unregister()

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handler: EventHandlerUPP = { _, event, userData -> OSStatus in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let hotkey = Unmanaged<WindowControlCarbonHotkey>.fromOpaque(userData).takeUnretainedValue()
            var hotKeyID = EventHotKeyID()
            GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard hotKeyID.signature == WindowControlCarbonHotkey.signature else {
                return OSStatus(eventNotHandledErr)
            }
            guard let action = WindowControlCarbonHotkey.action(for: hotKeyID.id) else {
                return OSStatus(eventNotHandledErr)
            }
            DispatchQueue.main.async { hotkey.onAction?(action) }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )

        let modifiers = UInt32(controlKey | optionKey)
        registerHotKey(id: Self.moveID, keyCode: UInt32(kVK_ANSI_M), modifiers: modifiers)
        registerHotKey(id: Self.sixteenNineID, keyCode: UInt32(kVK_ANSI_F), modifiers: modifiers)
        registerHotKey(id: Self.centerID, keyCode: UInt32(kVK_ANSI_C), modifiers: modifiers)
    }

    public func unregister() {
        for hotKeyRef in hotKeyRefs {
            UnregisterEventHotKey(hotKeyRef)
        }
        hotKeyRefs.removeAll()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    public static func action(for id: UInt32) -> WindowControlAction? {
        switch id {
        case moveID: return .moveToNextDisplay
        case sixteenNineID: return .forceSixteenNine
        case centerID: return .center
        default: return nil
        }
    }

    private func registerHotKey(id: UInt32, keyCode: UInt32, modifiers: UInt32) {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let hotKeyRef {
            hotKeyRefs.append(hotKeyRef)
        }
    }
}

public enum WindowControlShortcut {
    public static let moveDisplay = "⌃⌥M"
    public static let sixteenNine = "⌃⌥F"
    public static let center = "⌃⌥C"
}
