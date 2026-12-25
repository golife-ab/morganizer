import Foundation
import CryptoKit
import CommonCrypto


struct ProtoWriter {
    var bytes: [UInt8] = []
    init(capacity: Int = 64) { bytes.reserveCapacity(capacity) }

    static func varint(_ value: UInt64, into out: inout [UInt8]) {
        var v = value
        while v >= 0x80 { out.append(UInt8(truncatingIfNeeded: v) | 0x80); v >>= 7 }
        out.append(UInt8(v))
    }
    static func varintSize(_ v: UInt64) -> Int { v == 0 ? 1 : (70 - v.leadingZeroBitCount) / 7 }

    mutating func uint(_ field: Int, _ v: UInt64) {
        Self.varint(UInt64(field) << 3, into: &bytes)
        Self.varint(v, into: &bytes)
    }
    /// int32 and int64 alike: negative numbers go out as 64-bit two's complement.
    mutating func int(_ field: Int, _ v: Int64) { uint(field, UInt64(bitPattern: v)) }
    mutating func bool(_ field: Int, _ v: Bool) { uint(field, v ? 1 : 0) }
    mutating func data(_ field: Int, _ b: [UInt8]) { header(field, length: b.count); bytes += b }
    mutating func string(_ field: Int, _ s: String) { data(field, Array(s.utf8)) }
    mutating func message(_ field: Int, _ build: (inout ProtoWriter) -> Void) {
        var w = ProtoWriter()
        build(&w)
        data(field, w.bytes)
    }
    /// Tag and length of a field whose `length` bytes the caller appends next.
    mutating func header(_ field: Int, length: Int) {
        Self.varint(UInt64(field) << 3 | 2, into: &bytes)
        Self.varint(UInt64(length), into: &bytes)
    }
    /// How many bytes `header` plus its contents take.
    static func size(_ field: Int, length: Int) -> Int { varintSize(UInt64(field) << 3 | 2) + varintSize(UInt64(length)) + length }
}

/// A decoded protobuf message. Unknown fields are kept but never trusted: every
/// length is checked against what's left, and nesting is only followed on request.
struct ProtoMessage {
    private enum Value { case number(UInt64), data(ArraySlice<UInt8>) }
    private var fields: [(field: Int, value: Value)] = []
    static let maxFields = 4096

    init(_ bytes: [UInt8]) throws { try self.init(bytes[...]) }
    init(_ b: ArraySlice<UInt8>) throws {
        var i = b.startIndex
        func varint() throws -> UInt64 {
            var v: UInt64 = 0
            for shift in stride(from: UInt64(0), to: 70, by: 7) {
                guard i < b.endIndex else { throw DropError.truncated }
                let byte = b[i]; i += 1
                guard shift < 63 || byte <= 1 else { break }
                v |= UInt64(byte & 0x7f) << shift
                if byte < 0x80 { return v }
            }
            throw DropError.malformed("number")
        }
        while i < b.endIndex {
            let tag = try varint()
            guard tag >> 3 > 0, tag >> 3 < 1 << 29, fields.count < Self.maxFields else { throw DropError.malformed("field") }
            let field = Int(tag >> 3)
            switch tag & 7 {
            case 0: fields.append((field, .number(try varint())))
            case 2:
                let n = try varint()
                guard n <= UInt64(b.endIndex - i) else { throw DropError.truncated }
                fields.append((field, .data(b[i..<i + Int(n)]))); i += Int(n)
            case 1, 5: // Fixed-width numbers: nothing Morganizer reads uses them.
                let n = tag & 7 == 1 ? 8 : 4
                guard b.endIndex - i >= n else { throw DropError.truncated }
                i += n
            default: throw DropError.malformed("field type")
            }
        }
    }

    // As protobuf asks, the last value wins when a field repeats.
    func uint(_ field: Int) -> UInt64? {
        for f in fields.reversed() where f.field == field { if case .number(let v) = f.value { return v } }
        return nil
    }
    func int(_ field: Int) -> Int64? { uint(field).map { Int64(bitPattern: $0) } }
    func bool(_ field: Int) -> Bool { (uint(field) ?? 0) != 0 }
    func slice(_ field: Int) -> ArraySlice<UInt8>? {
        for f in fields.reversed() where f.field == field { if case .data(let d) = f.value { return d } }
        return nil
    }
    func data(_ field: Int) -> [UInt8]? { slice(field).map(Array.init) }
    func string(_ field: Int) -> String? { slice(field).map { String(decoding: $0, as: UTF8.self) } }
    func message(_ field: Int) throws -> ProtoMessage? { try slice(field).map { try ProtoMessage($0) } }
    func messages(_ field: Int) throws -> [ProtoMessage] {
        try fields.compactMap { f in
            guard f.field == field, case .data(let d) = f.value else { return nil }
            return try ProtoMessage(d)
        }
    }
}

