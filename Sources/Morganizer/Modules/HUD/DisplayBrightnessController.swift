import Foundation
import IOKit
import IOKit.graphics

public protocol BrightnessControlling: Sendable {
    func snapshot() -> HUDBrightnessSnapshot
    func setBrightnessScalar(_ scalar: Float)
}

/// Display brightness via public IOKit display parameters (main built-in panel when available).
public struct DisplayBrightnessController: BrightnessControlling {
    public init() {}

    public func snapshot() -> HUDBrightnessSnapshot {
        guard let service = primaryDisplayService() else {
            return .unavailable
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
            return .unavailable
        }
        return HUDBrightnessSnapshot(scalar: brightness, canControl: true)
    }

    public func setBrightnessScalar(_ scalar: Float) {
        guard let service = primaryDisplayService() else { return }
        defer { IOObjectRelease(service) }
        let clamped = min(1, max(0, scalar))
        _ = IODisplaySetFloatParameter(
            service,
            0,
            kIODisplayBrightnessKey as CFString,
            clamped
        )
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