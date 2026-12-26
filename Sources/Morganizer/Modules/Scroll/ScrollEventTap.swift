import CoreGraphics
import Foundation

public protocol ScrollEventTapping: AnyObject {
    var isTapping: Bool { get }
    func start() -> Bool
    func stop()
}

/// HID event tap that inverts vertical mouse-wheel deltas while leaving trackpad events unchanged.
public final class ScrollWheelEventTap: ScrollEventTapping {
    public private(set) var isTapping = false
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    public init() {}

    deinit {
        stop()
    }

    public func start() -> Bool {
        if isTapping { return true }
        let mask = 1 << CGEventType.scrollWheel.rawValue
        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let created = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: scrollWheelEventTapCallback,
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
        isTapping = true
        return true
    }

    public func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
        isTapping = false
    }

    fileprivate func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }
        guard type == .scrollWheel else {
            return Unmanaged.passUnretained(event)
        }
        let metadata = ScrollWheelEventTap.metadata(from: event)
        let transformed = MouseScrollInversion.transform(metadata, invertEnabled: true)
        if transformed != metadata {
            ScrollWheelEventTap.apply(transformed, to: event)
        }
        return Unmanaged.passUnretained(event)
    }

    public static func metadata(from event: CGEvent) -> ScrollWheelMetadata {
        ScrollWheelMetadata(
            isContinuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0,
            scrollPhase: event.getIntegerValueField(.scrollWheelEventScrollPhase),
            momentumPhase: event.getIntegerValueField(.scrollWheelEventMomentumPhase),
            deltaAxis1: event.getIntegerValueField(.scrollWheelEventDeltaAxis1),
            pointDeltaAxis1: event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1),
            fixedPtDeltaAxis1: event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
        )
    }

    public static func apply(_ metadata: ScrollWheelMetadata, to event: CGEvent) {
        event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: metadata.deltaAxis1)
        event.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: metadata.pointDeltaAxis1)
        event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: metadata.fixedPtDeltaAxis1)
    }
}

private func scrollWheelEventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    _ = proxy
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    let tap = Unmanaged<ScrollWheelEventTap>.fromOpaque(userInfo).takeUnretainedValue()
    return tap.handle(type: type, event: event)
}
