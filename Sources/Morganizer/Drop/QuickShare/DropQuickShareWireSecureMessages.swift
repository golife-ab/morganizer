import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Secure messages

/// Seals and opens the encrypted messages: AES-256-CBC, then HMAC-SHA256 over
/// everything. Both directions count their messages, so one can't be replayed,
/// dropped or swapped without the other side noticing.
final class QuickShareCipher {
    private let encryptKey, decryptKey: [UInt8]
    private let signKey, verifyKey: SymmetricKey
    private var sent: Int32 = 0
    private var received: Int32 = 0

    init(next: [UInt8], isClient: Bool = true) {
        let d2dSalt = Array(SHA256.hash(data: Data("D2D".utf8))), messageSalt = Array(SHA256.hash(data: Data("SecureMessage".utf8)))
        func pair(_ side: String) -> (encrypt: [UInt8], sign: SymmetricKey) {
            let base = QuickShareKeys.hkdf(next, salt: d2dSalt, info: Array(side.utf8))
            return (QuickShareKeys.hkdf(base, salt: messageSalt, info: Array("ENC:2".utf8)),
                    SymmetricKey(data: QuickShareKeys.hkdf(base, salt: messageSalt, info: Array("SIG:1".utf8))))
        }
        let mine = pair(isClient ? "client" : "server"), theirs = pair(isClient ? "server" : "client")
        encryptKey = mine.encrypt; signKey = mine.sign
        decryptKey = theirs.encrypt; verifyKey = theirs.sign
    }

    func seal(_ frame: [UInt8]) throws -> [UInt8] {
        try seal(prefix: frame, bodyCount: 0) { _ in }
    }

    /// Seals `prefix` followed by `bodyCount` bytes that `fill` writes in place,
    /// so a file goes from disk to ciphertext with one buffer on each side.
    /// Returns a whole TCP frame, length included.
    func seal(prefix: [UInt8], bodyCount: Int, iv: [UInt8] = QuickShareKeys.random(kCCBlockSizeAES128), fill: (UnsafeMutableRawBufferPointer) throws -> Void) throws -> [UInt8] {
        sent += 1
        // DeviceToDeviceMessage { sequence_number = 2, message = 1 }
        var plain = ProtoWriter(capacity: prefix.count + bodyCount + 24)
        plain.int(2, Int64(sent))
        plain.header(1, length: prefix.count + bodyCount)
        plain.bytes += prefix
        let at = plain.bytes.count
        plain.bytes.append(contentsOf: repeatElement(0, count: bodyCount))
        try plain.bytes.withUnsafeMutableBytes { try fill(UnsafeMutableRawBufferPointer(rebasing: $0[at...])) }

        // HeaderAndBody { header = 1, body = 2 }
        let cipherCount = (plain.bytes.count / kCCBlockSizeAES128 + 1) * kCCBlockSizeAES128
        var signed = ProtoWriter(capacity: 64)
        signed.message(1) { h in
            h.uint(1, 1)    // HMAC_SHA256
            h.uint(2, 2)    // AES_256_CBC
            h.data(5, iv)
            h.data(6, Self.metadata)
        }
        signed.header(2, length: cipherCount)

        // SecureMessage { header_and_body = 1, signature = 2 }
        let signedCount = signed.bytes.count + cipherCount
        let total = ProtoWriter.size(1, length: signedCount) + ProtoWriter.size(2, length: 32)
        var out = ProtoWriter(capacity: total + 4)
        out.bytes += LengthFramer.prefix(total)
        out.header(1, length: signedCount)
        let start = out.bytes.count
        out.bytes += signed.bytes
        let body = out.bytes.count
        out.bytes.append(contentsOf: repeatElement(0, count: cipherCount))
        let mac: [UInt8] = try out.bytes.withUnsafeMutableBytes { raw in
            var n = 0
            let status = CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding), encryptKey, encryptKey.count, iv,
                                 plain.bytes, plain.bytes.count, raw.baseAddress! + body, cipherCount, &n)
            guard status == kCCSuccess, n == cipherCount else { throw DropError.security("encryption failed") }
            return Array(HMAC<SHA256>.authenticationCode(for: UnsafeRawBufferPointer(rebasing: raw[start...]), using: signKey))
        }
        out.data(2, mac)
        return out.bytes
    }

    /// Checks the signature first, then decrypts, then checks the count.
    func open(_ message: [UInt8]) throws -> [UInt8] {
        let outer = try ProtoMessage(message)
        guard let signed = outer.slice(1), let mac = outer.slice(2), mac.count == 32,
              signed.withUnsafeBytes({ HMAC<SHA256>.isValidAuthenticationCode(Data(mac), authenticating: $0, using: verifyKey) })
        else { throw DropError.security("a message was altered on the way") }
        let inner = try ProtoMessage(signed)
        guard let header = try inner.message(1), let body = inner.data(2), header.uint(1) == 1, header.uint(2) == 2,
              let iv = header.data(5), iv.count == kCCBlockSizeAES128, !body.isEmpty, body.count % kCCBlockSizeAES128 == 0
        else { throw DropError.malformed("encrypted message") }
        var plain = [UInt8](repeating: 0, count: body.count)
        var n = 0
        let status = CCCrypt(CCOperation(kCCDecrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding), decryptKey, decryptKey.count, iv,
                             body, body.count, &plain, plain.count, &n)
        guard status == kCCSuccess else { throw DropError.security("decryption failed") }
        let d2d = try ProtoMessage(plain[..<n])
        received += 1
        guard d2d.int(2) == Int64(received), let frame = d2d.data(1) else { throw DropError.security("messages arrived out of order") }
        return frame
    }

    /// GcmMetadata { type = DEVICE_TO_DEVICE_MESSAGE, version = 1 }
    private static let metadata: [UInt8] = { var w = ProtoWriter(); w.uint(1, 13); w.uint(2, 1); return w.bytes }()
}

