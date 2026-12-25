import Carbon
import Foundation

public protocol WindowControlHotkeyRegistering: AnyObject {
    var onAction: ((WindowControlAction) -> Void)? { get set }
    @discardableResult
    func register(_ shortcuts: WindowControlShortcutSet) -> Set<WindowControlAction>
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

    @discardableResult
    public func register(_ shortcuts: WindowControlShortcutSet) -> Set<WindowControlAction> {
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

        var failures: Set<WindowControlAction> = []
        if !registerHotKey(id: Self.moveID, shortcut: shortcuts.moveToNextDisplay) {
            failures.insert(.moveToNextDisplay)
        }
        if !registerHotKey(id: Self.sixteenNineID, shortcut: shortcuts.forceSixteenNine) {
            failures.insert(.forceSixteenNine)
        }
        if !registerHotKey(id: Self.centerID, shortcut: shortcuts.center) {
            failures.insert(.center)
        }
        return failures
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

    public static func hotKeyID(for action: WindowControlAction) -> UInt32 {
        switch action {
        case .moveToNextDisplay: return moveID
        case .forceSixteenNine: return sixteenNineID
        case .center: return centerID
        }
    }

    private func registerHotKey(id: UInt32, shortcut: KeyboardShortcut) -> Bool {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: id)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let hotKeyRef {
            hotKeyRefs.append(hotKeyRef)
            return true
        }
        return false
    }
}

public enum WindowControlShortcut {
    public static var moveDisplay: String { WindowControlShortcutSet.defaults.moveToNextDisplay.displayString }
    public static var sixteenNine: String { WindowControlShortcutSet.defaults.forceSixteenNine.displayString }
    public static var center: String { WindowControlShortcutSet.defaults.center.displayString }
}
