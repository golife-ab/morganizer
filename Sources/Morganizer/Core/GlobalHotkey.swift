import AppKit
import Carbon

protocol GlobalHotkeyRegistering: AnyObject {
    var onPressed: (() -> Void)? { get set }

    /// Replaces any existing registration and returns whether the new one succeeded.
    @discardableResult
    func register(keyCode: UInt32, modifiers: UInt32) -> Bool
    func unregister()
}

/// Defaults to the island's Carbon signature `MRGZ`.
public final class GlobalHotkey: GlobalHotkeyRegistering {
    public static let signature: OSType = 0x4D_52_47_5A

    public var onPressed: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    private let eventSignature: OSType

    public init(signature: OSType = GlobalHotkey.signature) {
        eventSignature = signature
    }

    deinit {
        unregister()
    }

    @discardableResult
    public func register(keyCode: UInt32 = 49, modifiers: UInt32 = UInt32(optionKey)) -> Bool {
        unregister()

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))

        let handler: EventHandlerUPP = { _, event, userData -> OSStatus in
            guard let userData else { return OSStatus(eventNotHandledErr) }
            let hotkey = Unmanaged<GlobalHotkey>.fromOpaque(userData).takeUnretainedValue()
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
            if hotKeyID.signature == hotkey.eventSignature {
                DispatchQueue.main.async { hotkey.onPressed?() }
                return noErr
            }
            return OSStatus(eventNotHandledErr)
        }

        InstallEventHandler(GetApplicationEventTarget(), handler, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &eventHandler)

        let hotKeyID = EventHotKeyID(signature: eventSignature, id: 1)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        if status != noErr { unregister() }
        return status == noErr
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
