import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Bond compact binary (v1)

enum BondType: UInt8 {
    case stop = 0, stopBase = 1, bool = 2, uint8 = 3, uint16 = 4, uint32 = 5, uint64 = 6
    case float = 7, double = 8, string = 9, structure = 10, list = 11, set = 12, map = 13
    case int8 = 14, int16 = 15, int32 = 16, int64 = 17, wstring = 18
}

/// Bond compact binary is little-endian with LEB128 varints and zig-zag for
/// signed integers.
struct BondWriter {
    var bytes: [UInt8] = []
    init(capacity: Int = 256) { bytes.reserveCapacity(capacity) }

    mutating func field(_ type: BondType, _ id: UInt16) {
        let t = type.rawValue
        if id <= 5 { bytes.append(t | UInt8(id) << 5) }
        else if id <= 0xff { bytes.append(t | 0xc0); bytes.append(UInt8(id)) }
        else { bytes.append(t | 0xe0); bytes.append(UInt8(id & 0xff)); bytes.append(UInt8(id >> 8)) }
    }
    mutating func varint(_ value: UInt64) {
        var v = value
        while v >= 0x80 { bytes.append(UInt8(v & 0x7f) | 0x80); v >>= 7 }
        bytes.append(UInt8(v))
    }
    mutating func int32(_ v: Int32) { varint(UInt64(UInt32(bitPattern: (v << 1) ^ (v >> 31)))) }
    mutating func list(_ count: Int, of type: BondType) { bytes.append(type.rawValue); varint(UInt64(count)) }
    mutating func map(_ count: Int, key: BondType, value: BondType) { bytes.append(key.rawValue); bytes.append(value.rawValue); varint(UInt64(count)) }
    mutating func string(_ s: String) { let b = Array(s.utf8); varint(UInt64(b.count)); bytes.append(contentsOf: b) }
    mutating func wstring(_ s: String) {
        let units = Array(s.utf16)
        varint(UInt64(units.count))
        for u in units { bytes.append(UInt8(u & 0xff)); bytes.append(UInt8(u >> 8)) }
    }
    mutating func end() { bytes.append(BondType.stop.rawValue) }
}

/// A decoded Bond value, enough to read the ValueSets Windows sends.
indirect enum BondValue: Equatable {
    case unsigned(UInt64)
    case signed(Int64)
    case real(Double)
    case text(String)
    case list([BondValue])
    case bytes([UInt8])
    case structure([UInt16: BondValue])
    case map([(BondValue, BondValue)])

    static func == (a: BondValue, b: BondValue) -> Bool {
        switch (a, b) {
        case let (.unsigned(x), .unsigned(y)): return x == y
        case let (.signed(x), .signed(y)): return x == y
        case let (.real(x), .real(y)): return x == y
        case let (.text(x), .text(y)): return x == y
        case let (.list(x), .list(y)): return x == y
        case let (.bytes(x), .bytes(y)): return x == y
        case let (.structure(x), .structure(y)): return x == y
        case let (.map(x), .map(y)): return x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        default: return false
        }
    }
    var number: UInt64? {
        switch self { case .unsigned(let v): return v; case .signed(let v): return UInt64(bitPattern: v); default: return nil }
    }
}

struct BondReader {
    let bytes: [UInt8]
    var pos: Int
    var depth = 0
    init(_ bytes: [UInt8], at pos: Int = 0) { self.bytes = bytes; self.pos = pos }

    mutating func byte() throws -> UInt8 { guard pos < bytes.count else { throw DropError.truncated }; defer { pos += 1 }; return bytes[pos] }
    mutating func varint() throws -> UInt64 {
        var result: UInt64 = 0, shift: UInt64 = 0
        while true {
            let b = try byte()
            result |= UInt64(b & 0x7f) << shift
            if b & 0x80 == 0 { return result }
            shift += 7
            if shift > 63 { throw DropError.malformed("varint") }
        }
    }
    mutating func fieldHeader() throws -> (BondType, UInt16) {
        let b = try byte()
        guard let type = BondType(rawValue: b & 0x1f) else { throw DropError.malformed("bond type \(b & 0x1f)") }
        switch b >> 5 {
        case 6: return (type, UInt16(try byte()))
        case 7: let lo = UInt16(try byte()); let hi = UInt16(try byte()); return (type, hi << 8 | lo)
        default: return (type, UInt16(b >> 5))
        }
    }
    mutating func structure() throws -> [UInt16: BondValue] {
        depth += 1; defer { depth -= 1 }
        guard depth < 32 else { throw DropError.malformed("bond depth") }
        var fields: [UInt16: BondValue] = [:]
        while true {
            let (type, id) = try fieldHeader()
            if type == .stop { return fields }
            if type == .stopBase { continue }
            fields[id] = try value(type)
        }
    }
    mutating func value(_ type: BondType) throws -> BondValue {
        switch type {
        case .bool, .uint8: return .unsigned(UInt64(try byte()))
        case .int8: return .signed(Int64(Int8(bitPattern: try byte())))
        case .uint16, .uint32, .uint64: return .unsigned(try varint())
        case .int16, .int32, .int64:
            let z = try varint()
            return .signed(Int64(bitPattern: (z >> 1) ^ (0 &- (z & 1))))
        case .float:
            guard pos + 4 <= bytes.count else { throw DropError.truncated }
            var bits: UInt32 = 0; for i in 0..<4 { bits |= UInt32(bytes[pos + i]) << (8 * UInt32(i)) }; pos += 4
            return .real(Double(Float(bitPattern: bits)))
        case .double:
            guard pos + 8 <= bytes.count else { throw DropError.truncated }
            var bits: UInt64 = 0; for i in 0..<8 { bits |= UInt64(bytes[pos + i]) << (8 * UInt64(i)) }; pos += 8
            return .real(Double(bitPattern: bits))
        case .string:
            let n = Int(try varint())
            guard n >= 0, pos + n <= bytes.count else { throw DropError.truncated }
            defer { pos += n }
            return .text(String(decoding: bytes[pos..<pos + n], as: UTF8.self))
        case .wstring:
            let n = Int(try varint())
            guard n >= 0, pos + n * 2 <= bytes.count else { throw DropError.truncated }
            var units: [UInt16] = []; units.reserveCapacity(n)
            for i in 0..<n { units.append(UInt16(bytes[pos + 2 * i]) | UInt16(bytes[pos + 2 * i + 1]) << 8) }
            pos += n * 2
            return .text(String(decoding: units, as: UTF16.self))
        case .structure: return .structure(try structure())
        case .list, .set:
            guard let elem = BondType(rawValue: try byte() & 0x1f) else { throw DropError.malformed("list type") }
            let count = Int(try varint())
            guard count <= bytes.count - pos + 1 else { throw DropError.truncated }
            if elem == .uint8 || elem == .int8 {
                guard pos + count <= bytes.count else { throw DropError.truncated }
                defer { pos += count }
                return .bytes(Array(bytes[pos..<pos + count]))
            }
            var items: [BondValue] = []; items.reserveCapacity(min(count, 4096))
            for _ in 0..<count { items.append(try value(elem)) }
            return .list(items)
        case .map:
            guard let k = BondType(rawValue: try byte() & 0x1f), let v = BondType(rawValue: try byte() & 0x1f) else { throw DropError.malformed("map types") }
            let count = Int(try varint())
            guard count <= bytes.count - pos + 1 else { throw DropError.truncated }
            var pairs: [(BondValue, BondValue)] = []
            for _ in 0..<count { pairs.append((try value(k), try value(v))) }
            return .map(pairs)
        case .stop, .stopBase: throw DropError.malformed("unexpected stop")
        }
    }
}

