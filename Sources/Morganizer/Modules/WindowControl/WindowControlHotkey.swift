import Carbon
import Foundation

public protocol WindowControlHotkeyRegistering: AnyObject {
    var onAction: ((WindowControlAction) -> Void)? { get set }
    @discardableResult
    func register(
        _ shortcuts: WindowControlShortcutSet,
        excluding unavailable: Set<WindowControlAction>
    ) -> Set<WindowControlAction>
    func unregister()
}

/// Module-local Carbon hotkeys for window control. Distinct from `MRGZ`, `MRCB`, and `WUND`.
/// Arrow-key snap bindings are handled by the chord tap so two arrows can win over one.
public final class WindowControlCarbonHotkey: WindowControlHotkeyRegistering {
    public static let signature: OSType = 0x5743_544C // WCTL
    public static let moveID: UInt32 = 1
    public static let sixteenNineID: UInt32 = 2
    public static let centerID: UInt32 = 3
    public static let snapLeftID: UInt32 = 4
    public static let snapRightID: UInt32 = 5
    public static let fillVisibleID: UInt32 = 6
    public static let restoreID: UInt32 = 7
    public static let topLeftID: UInt32 = 8
    public static let topRightID: UInt32 = 9
    public static let bottomLeftID: UInt32 = 10
    public static let bottomRightID: UInt32 = 11

    public var onAction: ((WindowControlAction) -> Void)?

    private var hotKeyRefs: [EventHotKeyRef] = []
    private var eventHandler: EventHandlerRef?

    public init() {}

    deinit {
        unregister()
    }

    @discardableResult
    public func register(
        _ shortcuts: WindowControlShortcutSet,
        excluding unavailable: Set<WindowControlAction> = []
    ) -> Set<WindowControlAction> {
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
        for action in WindowControlAction.allCases where !unavailable.contains(action) {
            guard shortcuts.isEnabled(action), let shortcut = shortcuts[action] else { continue }
            if WindowControlCarbonHotkey.isArrowKey(shortcut.keyCode) { continue }
            if !registerHotKey(id: Self.hotKeyID(for: action), shortcut: shortcut) {
                failures.insert(action)
            }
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
        case snapLeftID: return .snapLeftHalf
        case snapRightID: return .snapRightHalf
        case fillVisibleID: return .enterFullScreen
        case restoreID: return .restorePreviousFrame
        case topLeftID: return .snapTopLeftQuarter
        case topRightID: return .snapTopRightQuarter
        case bottomLeftID: return .snapBottomLeftQuarter
        case bottomRightID: return .snapBottomRightQuarter
        default: return nil
        }
    }

    public static func hotKeyID(for action: WindowControlAction) -> UInt32 {
        switch action {
        case .moveToNextDisplay: return moveID
        case .forceSixteenNine: return sixteenNineID
        case .center: return centerID
        case .snapLeftHalf: return snapLeftID
        case .snapRightHalf: return snapRightID
        case .enterFullScreen: return fillVisibleID
        case .restorePreviousFrame: return restoreID
        case .snapTopLeftQuarter: return topLeftID
        case .snapTopRightQuarter: return topRightID
        case .snapBottomLeftQuarter: return bottomLeftID
        case .snapBottomRightQuarter: return bottomRightID
        }
    }

    public static func isArrowKey(_ keyCode: UInt32) -> Bool {
        keyCode == UInt32(kVK_LeftArrow)
            || keyCode == UInt32(kVK_RightArrow)
            || keyCode == UInt32(kVK_DownArrow)
            || keyCode == UInt32(kVK_UpArrow)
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
    public static var moveDisplay: String { WindowControlShortcutSet.defaults.displayString(for: .moveToNextDisplay) }
    public static var sixteenNine: String { WindowControlShortcutSet.defaults.displayString(for: .forceSixteenNine) }
    public static var center: String { WindowControlShortcutSet.defaults.displayString(for: .center) }
    public static var snapLeft: String { WindowControlShortcutSet.defaults.displayString(for: .snapLeftHalf) }
    public static var snapRight: String { WindowControlShortcutSet.defaults.displayString(for: .snapRightHalf) }
    public static var fillVisible: String { WindowControlShortcutSet.defaults.displayString(for: .enterFullScreen) }
}
