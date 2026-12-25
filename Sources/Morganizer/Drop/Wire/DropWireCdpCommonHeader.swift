import Foundation
import CryptoKit
import CommonCrypto


// MARK: - CDP common header

enum CDPMessageType: UInt8 { case none = 0, discovery = 1, connect = 2, control = 3, session = 4, ack = 5, reliabilityResponse = 6, disconnect = 7 }

enum CDPConnectType: UInt8 {
    case connectRequest = 0, connectResponse, deviceAuthRequest, deviceAuthResponse, userDeviceAuthRequest, userDeviceAuthResponse
    case authDoneRequest, authDoneResponse, connectFailure, upgradeRequest, upgradeResponse, upgradeFinalization
    case upgradeFinalizationResponse, transportRequest, transportConfirmation, upgradeFailure, deviceInfoMessage, deviceInfoResponseMessage
}

enum CDP {
    static let signature: UInt16 = 0x3030
    static let version: UInt8 = 3
    static let tcpPort: UInt16 = 5040
    static let udpPort: UInt16 = 5050
    static let fragmentSize = 16384
    static let hmacSize = 32
    static let rfcommServiceUUID = "c7f94713-891e-496a-a0e7-983a0946126e"
    static let microsoftCompanyID: UInt16 = 0x0006
    static let handshakeAppID = "0D472C30-80B5-4722-A279-0F3B97F0DCF2"
    static let nearShareAppName = "NearSharePlatform"
    /// Flags
    static let flagShouldAck: UInt16 = 0x1, flagHasHMAC: UInt16 = 0x2, flagEncrypted: UInt16 = 0x4
    /// Session id bit set on messages sent by the host (the receiver).
    static let hostFlag: UInt64 = 0x8000_0000
}

struct CDPHeader {
    var length: UInt16 = 0
    var type: CDPMessageType
    var flags: UInt16 = 0
    var sequence: UInt32 = 0
    var requestID: UInt64 = 0
    var fragmentIndex: UInt16 = 0
    var fragmentCount: UInt16 = 1
    var sessionID: UInt64 = 0
    var channelID: UInt64 = 0
    var extra: [(type: UInt8, value: [UInt8])] = []

    static let fixedSize = 40
    var size: Int { CDPHeader.fixedSize + extra.reduce(0) { $0 + 2 + $1.value.count } + 2 }

    func encoded(totalLength: Int) -> [UInt8] {
        var w = WireWriter(capacity: size)
        w.u16(CDP.signature); w.u16(UInt16(clamping: totalLength)); w.u8(CDP.version); w.u8(type.rawValue)
        w.u16(flags); w.u32(sequence); w.u64(requestID); w.u16(fragmentIndex); w.u16(fragmentCount)
        w.u64(sessionID); w.u64(channelID)
        for e in extra { w.u8(e.type); w.u8(UInt8(e.value.count)); w.raw(e.value) }
        w.u8(0); w.u8(0)
        return w.bytes
    }

    /// Parses a header from the start of `bytes`; returns it and its size.
    static func parse(_ bytes: [UInt8]) throws -> (CDPHeader, Int) {
        var r = WireReader(bytes)
        guard try r.u16() == CDP.signature else { throw DropError.malformed("signature") }
        let length = try r.u16()
        guard try r.u8() == CDP.version else { throw DropError.malformed("protocol version") }
        guard let type = CDPMessageType(rawValue: try r.u8()) else { throw DropError.malformed("message type") }
        var h = CDPHeader(length: length, type: type)
        h.flags = try r.u16(); h.sequence = try r.u32(); h.requestID = try r.u64()
        h.fragmentIndex = try r.u16(); h.fragmentCount = try r.u16()
        h.sessionID = try r.u64(); h.channelID = try r.u64()
        while true {
            let t = try r.u8(), n = try r.u8()
            if t == 0 { guard n == 0 else { throw DropError.malformed("header end") }; break }
            h.extra.append((t, try r.take(Int(n))))
        }
        return (h, r.pos)
    }

    func extra(_ type: UInt8) -> [UInt8]? { extra.first { $0.type == type }?.value }
    /// ReplyToId (header 1) is little-endian; the others are big-endian.
    var replyTo: UInt64? {
        guard let v = extra(1), v.count == 8 else { return nil }
        return v.enumerated().reduce(0) { $0 | UInt64($1.element) << (8 * UInt64($1.offset)) }
    }
    mutating func setReplyTo(_ id: UInt64) {
        extra.removeAll { $0.type == 1 }
        var w = WireWriter(); w.u64le(id); extra.append((1, w.bytes))
    }
    static func bigEndianExtra(_ type: UInt8, _ value: UInt64, bytes count: Int) -> (type: UInt8, value: [UInt8]) {
        var w = WireWriter(); if count == 4 { w.u32(UInt32(truncatingIfNeeded: value)) } else { w.u64(value) }
        return (type, w.bytes)
    }
}

/// A CorrelationVector (v1): 16 base64 characters, a dot, a counter.
enum CorrelationVector {
    static func make() -> [UInt8] {
        var raw = [UInt8](repeating: 0, count: 12)
        _ = SecRandomCopyBytes(kSecRandomDefault, raw.count, &raw)
        let base = Data(raw).base64EncodedString().prefix(16)
        return Array((base + ".0").utf8)
    }
}

