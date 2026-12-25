import Foundation
import CryptoKit
import CommonCrypto


// MARK: - TCP framing

/// Splits a byte stream into messages with a 4-byte big-endian length.
struct LengthFramer {
    /// Quick Share's own limit is 1 MB; anything longer is a broken stream.
    static let maxFrame = 1 << 20
    private var buffer: [UInt8] = []

    static func prefix(_ count: Int) -> [UInt8] { (0..<4).map { UInt8(truncatingIfNeeded: count >> (24 - 8 * $0)) } }

    mutating func push(_ bytes: [UInt8]) throws -> [[UInt8]] {
        buffer += bytes
        var out: [[UInt8]] = [], at = 0
        while buffer.count - at >= 4 {
            let n = buffer[at..<at + 4].reduce(0) { $0 << 8 | Int($1) }
            guard n > 0, n <= Self.maxFrame else { throw DropError.malformed("message length") }
            guard buffer.count - at - 4 >= n else { break }
            out.append(Array(buffer[at + 4..<at + 4 + n]))
            at += 4 + n
        }
        if at > 0 { buffer.removeFirst(at) }
        return out
    }
}

