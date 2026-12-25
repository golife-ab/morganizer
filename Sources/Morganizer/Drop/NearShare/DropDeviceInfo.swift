import Foundation
import Network
import Darwin
import CommonCrypto


// MARK: - Device info

enum DropDeviceInfo {
    /// MS-CDP has no Mac device type. Morganizer identifies as an Apple tablet
    /// (iPad, 7), the closest type Windows already accepts for Nearby sharing.
    static let cdpDeviceType = 7

    /// base64(SHA-512(name ‖ manufacturer ‖ model ‖ platform)), sent as the
    /// bytes of that base64 text (which JSON then base64-encodes again).
    static func deduplicationHint(name: String) -> String {
        let inner = Data("\(name)AppleMac3".utf8).sha512.base64EncodedString()
        return Data(inner.utf8).base64EncodedString()
    }

    static func describe(type: Int) -> (label: String, symbol: String, windows: Bool) {
        switch type {
        case 15: return ("Windows laptop", "laptopcomputer", true)
        case 9, 3: return ("Windows PC", "desktopcomputer", true)
        case 16: return ("Windows tablet", "ipad.landscape", true)
        case 14: return ("Surface Hub", "tv", true)
        case 13: return ("Windows IoT", "cpu", true)
        case 1, 2: return ("Xbox", "gamecontroller", true)
        case 8: return ("Android", "candybarphone", false)
        case 12: return ("Linux", "desktopcomputer", false)
        case 6: return ("iPhone", "iphone", false)
        case 7: return ("iPad", "ipad", false)
        default: return ("Computer", "desktopcomputer", false)
        }
    }
}

extension Data {
    var sha512: Data {
        var out = [UInt8](repeating: 0, count: 64)
        withUnsafeBytes { _ = CC_SHA512($0.baseAddress, CC_LONG(count), &out) }
        return Data(out)
    }
}

