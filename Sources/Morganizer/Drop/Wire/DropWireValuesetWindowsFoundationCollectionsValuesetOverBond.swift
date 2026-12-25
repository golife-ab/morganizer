import Foundation
import CryptoKit
import CommonCrypto


// MARK: - ValueSet (Windows.Foundation.Collections.ValueSet over Bond)

/// The property kinds NearShare uses. Raw values are Windows' PropertyType.
enum PropertyValue: Equatable {
    case uint32(UInt32)
    case uint64(UInt64)
    case string(String)
    case guid(UUID)
    case uint32Array([UInt32])
    case uint64Array([UInt64])
    case stringArray([String])
    case bytes([UInt8])
    case unknown(Int32)

    var typeCode: Int32 {
        switch self {
        case .uint32: return 5
        case .uint64: return 7
        case .guid: return 15
        case .bytes: return 20
        case .uint32Array: return 24
        case .uint64Array: return 26
        case .string: return 39
        case .stringArray: return 40
        case .unknown(let t): return t
        }
    }
}

/// An ordered string → value dictionary, serialized as Bond
/// `struct { 1: map<wstring, PropertyValue> }`.
struct ValueSet: Equatable {
    var entries: [(key: String, value: PropertyValue)] = []

    init(_ entries: [(String, PropertyValue)] = []) { self.entries = entries.map { (key: $0.0, value: $0.1) } }
    static func == (a: ValueSet, b: ValueSet) -> Bool { a.entries.count == b.entries.count && zip(a.entries, b.entries).allSatisfy { $0.key == $1.key && $0.value == $1.value } }

    subscript(key: String) -> PropertyValue? { entries.first { $0.key == key }?.value }
    func uint(_ key: String) -> UInt64? {
        switch self[key] { case .uint32(let v): return UInt64(v); case .uint64(let v): return v; default: return nil }
    }

    func encode(into w: inout BondWriter) {
        guard !entries.isEmpty else { w.end(); return }
        w.field(.map, 1)
        w.map(entries.count, key: .wstring, value: .structure)
        for (key, value) in entries {
            w.wstring(key)
            w.field(.int32, 0); w.int32(value.typeCode)
            switch value {
            case .uint32(let v): if v != 0 { w.field(.uint32, 104); w.varint(UInt64(v)) }
            case .uint64(let v): if v != 0 { w.field(.uint64, 106); w.varint(v) }
            case .string(let s): if !s.isEmpty { w.field(.string, 119); w.string(s) }
            case .guid(let u):
                let p = ValueSet.guidParts(u)
                w.field(.list, 114); w.list(1, of: .structure)
                if p.0 != 0 { w.field(.uint32, 0); w.varint(UInt64(p.0)) }
                if p.1 != 0 { w.field(.uint16, 1); w.varint(UInt64(p.1)) }
                if p.2 != 0 { w.field(.uint16, 2); w.varint(UInt64(p.2)) }
                if p.3 != 0 { w.field(.uint64, 3); w.varint(p.3) }
                w.end()
            case .bytes(let b): if !b.isEmpty { w.field(.list, 200); w.list(b.count, of: .uint8); w.bytes.append(contentsOf: b) }
            case .uint32Array(let a): if !a.isEmpty { w.field(.list, 204); w.list(a.count, of: .uint32); a.forEach { w.varint(UInt64($0)) } }
            case .uint64Array(let a): if !a.isEmpty { w.field(.list, 206); w.list(a.count, of: .uint64); a.forEach { w.varint($0) } }
            case .stringArray(let a): if !a.isEmpty { w.field(.list, 219); w.list(a.count, of: .string); a.forEach { w.string($0) } }
            case .unknown: break
            }
            w.end()
        }
        w.end()
    }

    func encoded() -> [UInt8] { var w = BondWriter(); encode(into: &w); return w.bytes }

    static func decode(_ bytes: [UInt8], at offset: Int = 0) throws -> ValueSet {
        var r = BondReader(bytes, at: offset)
        let top = try r.structure()
        var set = ValueSet()
        guard case .map(let pairs)? = top[1] else { return set }
        for (k, v) in pairs {
            guard case .text(let key) = k, case .structure(let f) = v else { continue }
            let type = Int32(truncatingIfNeeded: Int64(bitPattern: f[0]?.number ?? 0))
            set.entries.append((key: key, value: property(type: type, fields: f)))
        }
        return set
    }

    private static func property(type: Int32, fields f: [UInt16: BondValue]) -> PropertyValue {
        func nums(_ id: UInt16) -> [UInt64] { if case .list(let l)? = f[id] { return l.compactMap(\.number) }; return [] }
        switch type {
        case 1, 3, 5: return .uint32(UInt32(truncatingIfNeeded: f[104]?.number ?? f[102]?.number ?? f[100]?.number ?? 0))
        case 2, 4: return .uint32(UInt32(truncatingIfNeeded: f[103]?.number ?? f[101]?.number ?? 0))
        case 6, 7: return .uint64(f[106]?.number ?? f[105]?.number ?? 0)
        case 12: if case .text(let s)? = f[111] { return .string(s) }; return .string("")
        case 39: if case .text(let s)? = f[119] { return .string(s) }; return .string("")
        case 15:
            if case .list(let l)? = f[114], case .structure(let g)? = l.first {
                return .guid(guid(UInt32(truncatingIfNeeded: g[0]?.number ?? 0), UInt16(truncatingIfNeeded: g[1]?.number ?? 0),
                                  UInt16(truncatingIfNeeded: g[2]?.number ?? 0), g[3]?.number ?? 0))
            }
            return .unknown(type)
        case 20:
            if case .bytes(let b)? = f[200] { return .bytes(b) }
            return .bytes(nums(200).map { UInt8(truncatingIfNeeded: $0) })
        case 24: return .uint32Array(nums(204).map { UInt32(truncatingIfNeeded: $0) })
        case 26: return .uint64Array(nums(206))
        case 31, 40:
            if case .list(let l)? = f[type == 40 ? 219 : 211] { return .stringArray(l.compactMap { if case .text(let s) = $0 { return s }; return nil }) }
            return .stringArray([])
        default: return .unknown(type)
        }
    }

    /// .NET's Guid layout split into Bond's UUID struct: Data1..3 are the
    /// first three groups; Data4 is the last eight bytes read little-endian.
    static func guidParts(_ u: UUID) -> (UInt32, UInt16, UInt16, UInt64) {
        let b = withUnsafeBytes(of: u.uuid) { Array($0) }
        let d1 = UInt32(b[0]) << 24 | UInt32(b[1]) << 16 | UInt32(b[2]) << 8 | UInt32(b[3])
        let d2 = UInt16(b[4]) << 8 | UInt16(b[5])
        let d3 = UInt16(b[6]) << 8 | UInt16(b[7])
        var d4: UInt64 = 0
        for i in 0..<8 { d4 |= UInt64(b[8 + i]) << (8 * UInt64(i)) }
        return (d1, d2, d3, d4)
    }

    static func guid(_ d1: UInt32, _ d2: UInt16, _ d3: UInt16, _ d4: UInt64) -> UUID {
        var b = [UInt8](repeating: 0, count: 16)
        b[0] = UInt8(d1 >> 24); b[1] = UInt8((d1 >> 16) & 0xff); b[2] = UInt8((d1 >> 8) & 0xff); b[3] = UInt8(d1 & 0xff)
        b[4] = UInt8(d2 >> 8); b[5] = UInt8(d2 & 0xff); b[6] = UInt8(d3 >> 8); b[7] = UInt8(d3 & 0xff)
        for i in 0..<8 { b[8 + i] = UInt8((d4 >> (8 * UInt64(i))) & 0xff) }
        return UUID(uuid: (b[0], b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9], b[10], b[11], b[12], b[13], b[14], b[15]))
    }
}

