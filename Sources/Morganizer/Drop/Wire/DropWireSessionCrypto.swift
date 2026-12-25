import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Session crypto

/// Keys for one CDP session. Every message after the connect handshake is
/// AES-128-CBC encrypted with a per-message IV and carries an HMAC-SHA256
/// over the header and ciphertext.
final class CDPCryptor: @unchecked Sendable {
    private let aesKey: [UInt8], ivKey: [UInt8], hmacKey: [UInt8]

    init(secret: [UInt8]) throws {
        guard secret.count == 64 else { throw DropError.security("key length") }
        aesKey = Array(secret[0..<16]); ivKey = Array(secret[16..<32]); hmacKey = Array(secret[32..<64])
    }

    /// SHA-512(prefix ‖ ECDH x-coordinate ‖ suffix), as .NET's DeriveKeyFromHash.
    static let secretPrefix: [UInt8] = [0xD6, 0x37, 0xF1, 0xAA, 0xE2, 0xF0, 0x41, 0x8C]
    static let secretSuffix: [UInt8] = [0xA8, 0xF8, 0x1A, 0x57, 0x4E, 0x22, 0x8A, 0xB7]
    static func deriveSecret(_ shared: SharedSecret) -> [UInt8] {
        var h = SHA512()
        h.update(data: secretPrefix)
        shared.withUnsafeBytes { h.update(bufferPointer: $0) }
        h.update(data: secretSuffix)
        return Array(h.finalize())
    }

    private func iv(_ h: CDPHeader) -> [UInt8] {
        var w = WireWriter(capacity: 16)
        w.u64(h.sessionID); w.u32(h.sequence); w.u16(h.fragmentIndex); w.u16(h.fragmentCount)
        return aes(ivKey, iv: [UInt8](repeating: 0, count: 16), input: w.bytes, encrypt: true)
    }

    private func aes(_ key: [UInt8], iv: [UInt8], input: [UInt8], encrypt: Bool) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: input.count)
        var moved = 0
        let status = CCCrypt(CCOperation(encrypt ? kCCEncrypt : kCCDecrypt), CCAlgorithm(kCCAlgorithmAES), 0,
                             key, key.count, iv, input, input.count, &out, out.count, &moved)
        precondition(status == kCCSuccess && moved == input.count, "AES failed")
        return out
    }

    private func mac(_ parts: [[UInt8]]) -> [UInt8] {
        var ctx = CCHmacContext()
        CCHmacInit(&ctx, CCHmacAlgorithm(kCCHmacAlgSHA256), hmacKey, hmacKey.count)
        for p in parts { p.withUnsafeBufferPointer { CCHmacUpdate(&ctx, $0.baseAddress, $0.count) } }
        var out = [UInt8](repeating: 0, count: 32)
        CCHmacFinal(&ctx, &out)
        return out
    }

    /// Encrypts one fragment: [u32 length ‖ payload], PKCS#7-padded only when
    /// not already a multiple of the block size (Windows' rule).
    func seal(_ header: CDPHeader, payload: [UInt8]) -> [UInt8] {
        var plain = [UInt8](); plain.reserveCapacity(payload.count + 20)
        let n = UInt32(payload.count)
        plain += [UInt8(n >> 24), UInt8((n >> 16) & 0xff), UInt8((n >> 8) & 0xff), UInt8(n & 0xff)]
        plain += payload
        let rem = plain.count % 16
        if rem != 0 { plain += [UInt8](repeating: UInt8(16 - rem), count: 16 - rem) }
        var h = header
        h.flags |= CDP.flagEncrypted | CDP.flagHasHMAC
        let cipher = aes(aesKey, iv: iv(h), input: plain, encrypt: true)
        let head = h.encoded(totalLength: h.size + cipher.count)
        let tag = mac([head, cipher])
        var out = h.encoded(totalLength: h.size + cipher.count + CDP.hmacSize)
        out.reserveCapacity(out.count + cipher.count + 32)
        out += cipher; out += tag
        return out
    }

    /// Verifies and decrypts a received message body (everything after the header).
    func open(_ header: CDPHeader, headerBytes: [UInt8], body: ArraySlice<UInt8>) throws -> [UInt8] {
        guard header.flags & CDP.flagEncrypted != 0 else { return Array(body) }
        var cipher = Array(body)
        if header.flags & CDP.flagHasHMAC != 0 {
            guard cipher.count >= CDP.hmacSize else { throw DropError.truncated }
            let tag = Array(cipher.suffix(CDP.hmacSize))
            cipher.removeLast(CDP.hmacSize)
            var head = headerBytes
            let len = Int(header.length) - CDP.hmacSize
            head[2] = UInt8((len >> 8) & 0xff); head[3] = UInt8(len & 0xff)
            guard constantTimeEqual(mac([head, cipher]), tag) else { throw DropError.security("message authentication failed") }
        }
        guard cipher.count % 16 == 0, !cipher.isEmpty else { throw DropError.malformed("cipher length") }
        let plain = aes(aesKey, iv: iv(header), input: cipher, encrypt: false)
        var r = WireReader(plain)
        let n = Int(try r.u32())
        guard n <= plain.count - 4 else { throw DropError.malformed("payload length") }
        return Array(plain[4..<4 + n])
    }

    private func constantTimeEqual(_ a: [UInt8], _ b: [UInt8]) -> Bool {
        guard a.count == b.count else { return false }
        var d: UInt8 = 0
        for i in 0..<a.count { d |= a[i] ^ b[i] }
        return d == 0
    }
}

