import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Big-endian bytes

struct WireWriter {
    var bytes: [UInt8] = []
    init(capacity: Int = 64) { bytes.reserveCapacity(capacity) }
    mutating func u8(_ v: UInt8) { bytes.append(v) }
    mutating func u16(_ v: UInt16) { bytes.append(UInt8(v >> 8)); bytes.append(UInt8(v & 0xff)) }
    mutating func i16(_ v: Int16) { u16(UInt16(bitPattern: v)) }
    mutating func u32(_ v: UInt32) { for s in stride(from: 24, through: 0, by: -8) { bytes.append(UInt8((v >> UInt32(s)) & 0xff)) } }
    mutating func i32(_ v: Int32) { u32(UInt32(bitPattern: v)) }
    mutating func u64(_ v: UInt64) { for s in stride(from: 56, through: 0, by: -8) { bytes.append(UInt8((v >> UInt64(s)) & 0xff)) } }
    mutating func u64le(_ v: UInt64) { for s in stride(from: 0, through: 56, by: 8) { bytes.append(UInt8((v >> UInt64(s)) & 0xff)) } }
    mutating func raw<C: Collection>(_ b: C) where C.Element == UInt8 { bytes.append(contentsOf: b) }
    /// u16 length + bytes.
    mutating func lengthPrefixed(_ b: [UInt8]) { u16(UInt16(clamping: b.count)); raw(b) }
    /// u16 byte length + UTF-8 + a trailing NUL (the NUL isn't counted).
    mutating func string(_ s: String) { let b = Array(s.utf8); u16(UInt16(clamping: b.count)); raw(b); u8(0) }
}

struct WireReader {
    let bytes: [UInt8]
    var pos: Int
    init(_ bytes: [UInt8], at pos: Int = 0) { self.bytes = bytes; self.pos = pos }
    var remaining: Int { bytes.count - pos }
    mutating func u8() throws -> UInt8 { guard remaining >= 1 else { throw DropError.truncated }; defer { pos += 1 }; return bytes[pos] }
    mutating func u16() throws -> UInt16 { guard remaining >= 2 else { throw DropError.truncated }; defer { pos += 2 }; return UInt16(bytes[pos]) << 8 | UInt16(bytes[pos + 1]) }
    mutating func i16() throws -> Int16 { Int16(bitPattern: try u16()) }
    mutating func u32() throws -> UInt32 { guard remaining >= 4 else { throw DropError.truncated }; var v: UInt32 = 0; for i in 0..<4 { v = v << 8 | UInt32(bytes[pos + i]) }; pos += 4; return v }
    mutating func i32() throws -> Int32 { Int32(bitPattern: try u32()) }
    mutating func u64() throws -> UInt64 { guard remaining >= 8 else { throw DropError.truncated }; var v: UInt64 = 0; for i in 0..<8 { v = v << 8 | UInt64(bytes[pos + i]) }; pos += 8; return v }
    mutating func take(_ n: Int) throws -> [UInt8] { guard n >= 0, remaining >= n else { throw DropError.truncated }; defer { pos += n }; return Array(bytes[pos..<pos + n]) }
    mutating func lengthPrefixed() throws -> [UInt8] { try take(Int(try u16())) }
    mutating func string() throws -> String {
        let n = Int(try u16())
        let b = try take(n)
        if remaining > 0 { _ = try u8() } // trailing NUL
        return String(decoding: b, as: UTF8.self)
    }
    mutating func rest() -> [UInt8] { defer { pos = bytes.count }; return Array(bytes[pos...]) }
}

