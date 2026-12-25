import CoreGraphics
import Darwin
import Foundation
import IOKit
import IOKit.graphics

public protocol BrightnessControlling: Sendable {
    func snapshot() -> HUDBrightnessSnapshot
    func setBrightnessScalar(_ scalar: Float)
}

/// Reads and writes brightness for the built-in panel when one is online.
public struct DisplayBrightnessController: BrightnessControlling {
    private let displayServices: any BrightnessBackend
    private let ioDisplayConnect: any BrightnessBackend

    public init() {
        self.init(
            displayServices: DisplayServicesBrightnessBackend(),
            ioDisplayConnect: IODisplayConnectBrightnessBackend()
        )
    }

    init(
        displayServices: any BrightnessBackend,
        ioDisplayConnect: any BrightnessBackend
    ) {
        self.displayServices = displayServices
        self.ioDisplayConnect = ioDisplayConnect
    }

    public func snapshot() -> HUDBrightnessSnapshot {
        if let brightness = displayServices.readBrightness() {
            return HUDBrightnessSnapshot(scalar: Self.clamp(brightness), canControl: true)
        }
        if let brightness = ioDisplayConnect.readBrightness() {
            return HUDBrightnessSnapshot(scalar: Self.clamp(brightness), canControl: true)
        }
        return .unavailable
    }

    public func setBrightnessScalar(_ scalar: Float) {
        let clamped = Self.clamp(scalar)
        if displayServices.writeBrightness(clamped) {
            return
        }
        _ = ioDisplayConnect.writeBrightness(clamped)
    }

    static func clamp(_ scalar: Float) -> Float {
        min(1, max(0, scalar))
    }
}

protocol BrightnessBackend: Sendable {
    func readBrightness() -> Float?
    func writeBrightness(_ scalar: Float) -> Bool
}

struct OnlineDisplay: Equatable, Sendable {
    var id: CGDirectDisplayID
    var isBuiltIn: Bool
}

protocol OnlineDisplayProviding: Sendable {
    func onlineDisplays() -> [OnlineDisplay]
    func mainDisplayID() -> CGDirectDisplayID
}

/// Prefers a built-in panel and falls back to the main display in clamshell or desktop setups.
struct PreferredBrightnessDisplaySelector: Sendable {
    private let displays: any OnlineDisplayProviding

    init(displays: any OnlineDisplayProviding = CoreGraphicsOnlineDisplayProvider()) {
        self.displays = displays
    }

    func preferredDisplayID() -> CGDirectDisplayID {
        if let builtIn = displays.onlineDisplays().first(where: \.isBuiltIn) {
            return builtIn.id
        }
        return displays.mainDisplayID()
    }
}

struct CoreGraphicsOnlineDisplayProvider: OnlineDisplayProviding {
    func onlineDisplays() -> [OnlineDisplay] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success, count > 0 else {
            return []
        }
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        var filled = count
        let status = ids.withUnsafeMutableBufferPointer { buffer in
            CGGetOnlineDisplayList(count, buffer.baseAddress, &filled)
        }
        guard status == .success else {
            return []
        }
        return ids.prefix(Int(filled)).map { id in
            OnlineDisplay(id: id, isBuiltIn: CGDisplayIsBuiltin(id) != 0)
        }
    }

    func mainDisplayID() -> CGDirectDisplayID {
        CGMainDisplayID()
    }
}

/// Apple Silicon brightness via DisplayServices, loaded once for the process lifetime.
struct DisplayServicesBrightnessBackend: BrightnessBackend {
    private let api: DisplayServicesAPI?
    private let selector: PreferredBrightnessDisplaySelector

    init(
        api: DisplayServicesAPI? = DisplayServicesAPI.shared,
        selector: PreferredBrightnessDisplaySelector = PreferredBrightnessDisplaySelector()
    ) {
        self.api = api
        self.selector = selector
    }

    func readBrightness() -> Float? {
        guard let api else { return nil }
        let displayID = selector.preferredDisplayID()
        if let canChangeBrightness = api.canChangeBrightness, !canChangeBrightness(displayID) {
            return nil
        }
        var brightness: Float = 0
        let status = api.getBrightness(displayID, &brightness)
        guard status == 0 else { return nil }
        return brightness
    }

    func writeBrightness(_ scalar: Float) -> Bool {
        guard let api else { return false }
        let displayID = selector.preferredDisplayID()
        if let canChangeBrightness = api.canChangeBrightness, !canChangeBrightness(displayID) {
            return false
        }
        return api.setBrightness(displayID, scalar) == 0
    }
}

/// Process-lifetime DisplayServices symbols. The handle is opened once and never closed.
struct DisplayServicesAPI: @unchecked Sendable {
    let handle: UnsafeMutableRawPointer
    let getBrightness: DisplayServicesGetBrightnessFn
    let setBrightness: DisplayServicesSetBrightnessFn
    let canChangeBrightness: DisplayServicesCanChangeBrightnessFn?

    static let shared: DisplayServicesAPI? = DisplayServicesAPI.load()

    static func load() -> DisplayServicesAPI? {
        let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
        guard let handle = dlopen(path, RTLD_LAZY) else {
            return nil
        }
        guard
            let getSymbol = dlsym(handle, "DisplayServicesGetBrightness"),
            let setSymbol = dlsym(handle, "DisplayServicesSetBrightness")
        else {
            dlclose(handle)
            return nil
        }
        let canChange: DisplayServicesCanChangeBrightnessFn?
        if let canSymbol = dlsym(handle, "DisplayServicesCanChangeBrightness") {
            canChange = unsafeBitCast(canSymbol, to: DisplayServicesCanChangeBrightnessFn.self)
        } else {
            canChange = nil
        }
        return DisplayServicesAPI(
            handle: handle,
            getBrightness: unsafeBitCast(getSymbol, to: DisplayServicesGetBrightnessFn.self),
            setBrightness: unsafeBitCast(setSymbol, to: DisplayServicesSetBrightnessFn.self),
            canChangeBrightness: canChange
        )
    }
}

typealias DisplayServicesGetBrightnessFn = @convention(c) (
    CGDirectDisplayID,
    UnsafeMutablePointer<Float>
) -> Int32

typealias DisplayServicesSetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

typealias DisplayServicesCanChangeBrightnessFn = @convention(c) (CGDirectDisplayID) -> Bool

/// Intel fallback that talks to IODisplayConnect brightness parameters.
struct IODisplayConnectBrightnessBackend: BrightnessBackend {
    func readBrightness() -> Float? {
        guard let service = primaryDisplayService() else {
            return nil
        }
        defer { IOObjectRelease(service) }
        var brightness = Float(0)
        let status = IODisplayGetFloatParameter(
            service,
            0,
            kIODisplayBrightnessKey as CFString,
            &brightness
        )
        guard status == KERN_SUCCESS else {
            return nil
        }
        return brightness
    }

    func writeBrightness(_ scalar: Float) -> Bool {
        guard let service = primaryDisplayService() else {
            return false
        }
        defer { IOObjectRelease(service) }
        let status = IODisplaySetFloatParameter(
            service,
            0,
            kIODisplayBrightnessKey as CFString,
            scalar
        )
        return status == KERN_SUCCESS
    }

    private func primaryDisplayService() -> io_service_t? {
        var iterator: io_iterator_t = 0
        let match = IOServiceMatching("IODisplayConnect")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, match, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var fallback: io_service_t?
        while case let service = IOIteratorNext(iterator), service != 0 {
            if displayLooksBuiltIn(service) {
                if let fallback {
                    IOObjectRelease(fallback)
                }
                return service
            }
            if fallback == nil {
                fallback = service
            } else {
                IOObjectRelease(service)
            }
        }
        return fallback
    }

    private func displayLooksBuiltIn(_ service: io_service_t) -> Bool {
        guard let info = IODisplayCreateInfoDictionary(service, IOOptionBits(kIODisplayOnlyPreferredName)).takeRetainedValue() as? [String: Any] else {
            return false
        }
        if let type = info[kIODisplayLocationKey as String] as? String {
            return type.localizedCaseInsensitiveContains("built-in")
        }
        if let product = info["DisplayProductName"] as? String {
            return product.localizedCaseInsensitiveContains("built-in")
        }
        return false
    }
}
