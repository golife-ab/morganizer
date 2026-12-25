import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Adverts

/// What a device says about itself: in its Bonjour record, and in the first
/// message of a connection.
struct QuickShareAdvert: Equatable {
    enum Kind: Int, Codable {
        case unknown = 0, phone, tablet, laptop, car, foldable, headset
        var label: String {
            switch self {
            case .unknown: return "Device"
            case .phone: return "Android phone"
            case .tablet: return "Android tablet"
            case .laptop: return "Laptop"
            case .car: return "Car"
            case .foldable: return "Android foldable"
            case .headset: return "Android headset"
            }
        }
        var symbol: String {
            switch self {
            case .unknown, .phone: return "smartphone"
            case .tablet, .foldable: return "ipad"
            case .laptop: return "laptopcomputer"
            case .car: return "car"
            case .headset: return "visionpro"
            }
        }
    }

    /// Nil when the device is hidden; then only a QR code's owner can read it.
    var name: String?
    var kind: Kind
    var qrData: [UInt8]?

    init(name: String?, kind: Kind, qrData: [UInt8]? = nil) { self.name = name; self.kind = kind; self.qrData = qrData }

    init?(_ b: [UInt8]) {
        guard b.count >= 17, b[0] >> 5 <= 1 else { return nil }
        kind = Kind(rawValue: Int(b[0] >> 1 & 7)) ?? .unknown
        var i = 17
        if b[0] & 0x10 == 0 {
            guard i < b.count, b[i] > 0, b.count - i - 1 >= Int(b[i]) else { return nil }
            name = Self.clean(String(decoding: b[i + 1..<i + 1 + Int(b[i])], as: UTF8.self))
            guard name != nil else { return nil }
            i += 1 + Int(b[i])
        }
        // Extras: type, length, value.
        while b.count - i >= 2 {
            let n = Int(b[i + 1])
            guard b.count - i - 2 >= n else { break }
            if b[i] == 1 { qrData = Array(b[i + 2..<i + 2 + n]) }
            i += 2 + n
        }
    }

    var bytes: [UInt8] {
        var out = [UInt8(kind.rawValue << 1) | (name == nil ? 0x10 : 0)] + QuickShareKeys.random(16)
        if let name {
            var n = name
            while n.utf8.count > 255 { n.removeLast() }
            out.append(UInt8(n.utf8.count)); out += Array(n.utf8)
        }
        if let qrData { out += [1, UInt8(qrData.count)] + qrData }
        return out
    }

    /// Names come from strangers' devices: one line, no control or
    /// text-direction characters, and not too long.
    static func clean(_ raw: String) -> String? {
        let bad = CharacterSet.controlCharacters.union(.newlines).union(CharacterSet(charactersIn: "\u{200E}\u{200F}"))
            .union(CharacterSet(charactersIn: "\u{202A}"..."\u{202E}")).union(CharacterSet(charactersIn: "\u{2066}"..."\u{2069}"))
        let s = String(String.UnicodeScalarView(raw.unicodeScalars.filter { !bad.contains($0) })).trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? nil : String(s.prefix(64))
    }

    // MARK: Bonjour service names

    static let serviceType = "_FC9F5ED42C8A._tcp" // SHA-256("NearbySharing"), first 6 bytes
    private static let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz")
    static func newEndpointID() -> String { String((0..<4).map { _ in alphabet.randomElement()! }) }

    static func serviceName(endpointID: String) -> String { Data([0x23] + Array(endpointID.utf8) + [0xFC, 0x9F, 0x5E, 0, 0]).base64URL }
    static func endpointID(serviceName: String) -> String? {
        guard let b = Data(base64URL: serviceName).map(Array.init), b.count >= 8, Array(b[5..<8]) == [0xFC, 0x9F, 0x5E] else { return nil }
        let id = b[1..<5]
        guard id.allSatisfy({ $0.isASCIIAlphanumeric }) else { return nil }
        return String(decoding: id, as: UTF8.self)
    }
}

