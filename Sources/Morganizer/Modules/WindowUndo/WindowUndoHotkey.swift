import Carbon
import Foundation

public protocol WindowUndoHotkeyRegistering: AnyObject {
    var onPressed: (() -> Void)? { get set }
    func register()
    func unregister()
}

/// Module-local Carbon hotkey for Reopen Last (`⌃⌥Z`). Distinct from the island `MRGZ` hotkey.
public final class WindowUndoCarbonHotkey: WindowUndoHotkeyRegistering {
    public static let signature: OSType = 0x5755_4E44
    public static let keyCodeZ: UInt32 = 6

    public var onPressed: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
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
            let hotkey = Unmanaged<WindowUndoCarbonHotkey>.fromOpaque(userData).takeUnretainedValue()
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
            if hotKeyID.signature == WindowUndoCarbonHotkey.signature {
                DispatchQueue.main.async { hotkey.onPressed?() }
                return noErr
            }
            return OSStatus(eventNotHandledErr)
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
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: 1)
        RegisterEventHotKey(Self.keyCodeZ, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }
}
