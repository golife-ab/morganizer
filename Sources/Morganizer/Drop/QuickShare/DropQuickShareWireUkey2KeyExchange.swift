import Foundation
import CryptoKit
import CommonCrypto


// MARK: - UKEY2 key exchange

enum QuickShareKeys {
    static func hkdf(_ key: [UInt8], salt: [UInt8], info: [UInt8], count: Int = 32) -> [UInt8] {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: key), salt: salt, info: info, outputByteCount: count).withUnsafeBytes(Array.init)
    }
    static func random(_ count: Int) -> [UInt8] {
        var system = SystemRandomNumberGenerator() // the kernel's, safe for keys
        return (0..<count).map { _ in system.next() }
    }

    /// `securemessage.GenericPublicKey`. Coordinates are two's complement, so
    /// one with its top bit set gets a zero byte in front.
    static func encode(_ key: P256.KeyAgreement.PublicKey) -> [UInt8] {
        let raw = Array(key.rawRepresentation)
        func signed(_ c: ArraySlice<UInt8>) -> [UInt8] {
            var c = Array(c.drop { $0 == 0 })
            if c.isEmpty || c[0] & 0x80 != 0 { c.insert(0, at: 0) }
            return c
        }
        var w = ProtoWriter(capacity: 80)
        w.uint(1, 1) // EC_P256
        w.message(2) { $0.data(1, signed(raw[..<32])); $0.data(2, signed(raw[32...])) }
        return w.bytes
    }

    static func decode(_ bytes: [UInt8]) throws -> P256.KeyAgreement.PublicKey {
        let m = try ProtoMessage(bytes)
        guard m.uint(1) == 1, let point = try m.message(2), let x = point.data(1), let y = point.data(2) else { throw DropError.security("invalid public key") }
        func fixed(_ c: [UInt8]) throws -> [UInt8] {
            let c = Array(c.drop { $0 == 0 })
            guard c.count <= 32 else { throw DropError.security("invalid public key") }
            return [UInt8](repeating: 0, count: 32 - c.count) + c
        }
        guard let key = try? P256.KeyAgreement.PublicKey(rawRepresentation: fixed(x) + fixed(y)) else { throw DropError.security("invalid public key") }
        return key
    }

    /// The four digits both screens show, so people can compare them.
    static func pin(_ auth: [UInt8]) -> String {
        var hash = 0, multiplier = 1
        for b in auth {
            hash = (hash + Int(Int8(bitPattern: b)) * multiplier) % 9973
            multiplier = multiplier * 31 % 9973
        }
        return String(format: "%04d", abs(hash))
    }
}

/// The Mac's side of UKEY2. It commits to its key before seeing the phone's,
/// so nobody in between can pick a key that makes both PINs match.
struct Ukey2Client {
    enum Message { static let alert: UInt64 = 1, clientInit: UInt64 = 2, serverInit: UInt64 = 3, clientFinish: UInt64 = 4 }
    static let nextProtocol = "AES_256_CBC-HMAC_SHA256"
    static let p256SHA512: UInt64 = 100

    let clientInit: [UInt8]
    let clientFinish: [UInt8]
    private let key: P256.KeyAgreement.PrivateKey

    init(key: P256.KeyAgreement.PrivateKey = .init(), random: [UInt8] = QuickShareKeys.random(32)) {
        self.key = key
        let finish = Self.wrap(Message.clientFinish) { $0.data(1, QuickShareKeys.encode(key.publicKey)) }
        clientFinish = finish
        clientInit = Self.wrap(Message.clientInit) { w in
            w.uint(1, 1) // version
            w.data(2, random)
            w.message(3) { $0.uint(1, Ukey2Client.p256SHA512); $0.data(2, Array(SHA512.hash(data: finish))) }
            w.string(4, Ukey2Client.nextProtocol)
        }
    }

    static func wrap(_ type: UInt64, _ build: (inout ProtoWriter) -> Void) -> [UInt8] {
        var w = ProtoWriter(capacity: 160)
        w.uint(1, type)
        w.message(2, build)
        return w.bytes
    }

    struct Secrets { let auth: [UInt8], next: [UInt8] }

    /// Checks the phone's reply and derives the shared secrets.
    func secrets(serverInit raw: [UInt8]) throws -> Secrets {
        let outer = try ProtoMessage(raw)
        if outer.uint(1) == Message.alert { throw DropError.refused("The phone couldn't agree on encryption with this Mac.") }
        guard outer.uint(1) == Message.serverInit, let m = try outer.message(2) else { throw DropError.malformed("key exchange") }
        guard m.uint(1) == 1, m.data(2)?.count == 32, m.uint(3) == Self.p256SHA512, let pub = m.data(4) else { throw DropError.security("unsupported key exchange") }
        // This is also where a point that isn't on the curve gets turned away.
        guard let shared = try? key.sharedSecretFromKeyAgreement(with: QuickShareKeys.decode(pub)) else { throw DropError.security("invalid public key") }
        let secret = shared.withUnsafeBytes { Array(SHA256.hash(data: Data($0))) }
        return Self.derive(secret, transcript: clientInit + raw)
    }

    static func derive(_ secret: [UInt8], transcript: [UInt8]) -> Secrets {
        Secrets(auth: QuickShareKeys.hkdf(secret, salt: Array("UKEY2 v1 auth".utf8), info: transcript),
                next: QuickShareKeys.hkdf(secret, salt: Array("UKEY2 v1 next".utf8), info: transcript))
    }
}

