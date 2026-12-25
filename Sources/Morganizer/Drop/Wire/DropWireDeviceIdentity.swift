import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Device identity

/// The self-signed certificate CDP authenticates with. A new one is made each
/// time Morganizer starts, so the Mac can't be tracked across sessions; Windows'
/// "Everyone nearby" mode doesn't need a stable identity.
final class CDPIdentity: @unchecked Sendable {
    let signingKey = P256.Signing.PrivateKey()
    let certificate: [UInt8]
    let name: String

    init(name: String) {
        self.name = name
        certificate = CDPIdentity.makeCertificate(key: signingKey, commonName: "Ms-Cdp")
    }

    /// SHA-256 over (host nonce ‖ client nonce ‖ certificate), nonces
    /// little-endian, signed as a raw r‖s pair.
    func thumbprint(hostNonce: UInt64, clientNonce: UInt64) -> [UInt8] {
        let data = CDPIdentity.thumbprintData(certificate, hostNonce: hostNonce, clientNonce: clientNonce)
        return Array((try? signingKey.signature(for: data).rawRepresentation) ?? Data())
    }

    static func thumbprintData(_ cert: [UInt8], hostNonce: UInt64, clientNonce: UInt64) -> Data {
        var w = WireWriter(capacity: 16 + cert.count)
        w.u64le(hostNonce); w.u64le(clientNonce); w.raw(cert)
        return Data(w.bytes)
    }

    static func verify(certificate: [UInt8], signature: [UInt8], hostNonce: UInt64, clientNonce: UInt64) -> Bool {
        guard let key = publicKey(fromCertificate: certificate),
              let sig = (try? P256.Signing.ECDSASignature(rawRepresentation: signature)) ?? (try? P256.Signing.ECDSASignature(derRepresentation: signature))
        else { return false }
        return key.isValidSignature(sig, for: thumbprintData(certificate, hostNonce: hostNonce, clientNonce: clientNonce))
    }

    /// Finds the uncompressed P-256 point in a certificate's SubjectPublicKeyInfo.
    static func publicKey(fromCertificate der: [UInt8]) -> P256.Signing.PublicKey? {
        let ecOID: [UInt8] = [0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01]
        guard let o = find(ecOID, in: der, from: 0) else { return nil }
        let bitString: [UInt8] = [0x03, 0x42, 0x00, 0x04]
        guard let b = find(bitString, in: der, from: o), b + 4 + 64 <= der.count else { return nil }
        return try? P256.Signing.PublicKey(x963Representation: Data(der[(b + 3)..<(b + 4 + 64)]))
    }

    static func fingerprint(_ cert: [UInt8]) -> String {
        SHA256.hash(data: cert).prefix(8).map { String(format: "%02X", $0) }.joined(separator: ":")
    }

    private static func find(_ needle: [UInt8], in hay: [UInt8], from start: Int) -> Int? {
        guard needle.count <= hay.count else { return nil }
        var i = start
        while i + needle.count <= hay.count {
            if hay[i] == needle[0] && Array(hay[i..<i + needle.count]) == needle { return i }
            i += 1
        }
        return nil
    }

    // Minimal DER for an X.509 v3 ECDSA-SHA256 self-signed certificate.
    static func makeCertificate(key: P256.Signing.PrivateKey, commonName: String) -> [UInt8] {
        func tlv(_ tag: UInt8, _ body: [UInt8]) -> [UInt8] {
            var out = [tag]
            let n = body.count
            if n < 0x80 { out.append(UInt8(n)) }
            else if n <= 0xff { out += [0x81, UInt8(n)] }
            else { out += [0x82, UInt8(n >> 8), UInt8(n & 0xff)] }
            return out + body
        }
        func seq(_ parts: [UInt8]...) -> [UInt8] { tlv(0x30, parts.flatMap { $0 }) }
        let ecdsaSHA256 = seq(tlv(0x06, [0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x04, 0x03, 0x02]))
        let name = seq(tlv(0x31, seq(tlv(0x06, [0x55, 0x04, 0x03]), tlv(0x0C, Array(commonName.utf8)))))
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX"); fmt.timeZone = TimeZone(identifier: "UTC"); fmt.dateFormat = "yyMMddHHmmss'Z'"
        let now = Date().addingTimeInterval(-3600)
        let validity = seq(tlv(0x17, Array(fmt.string(from: now).utf8)), tlv(0x17, Array(fmt.string(from: now.addingTimeInterval(5 * 365 * 86400)).utf8)))
        var serial = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, serial.count, &serial)
        serial[0] &= 0x7f; if serial[0] == 0 { serial[0] = 1 }
        let spki = seq(seq(tlv(0x06, [0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01]), tlv(0x06, [0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07])),
                       tlv(0x03, [0x00] + Array(key.publicKey.x963Representation)))
        let tbs = seq(tlv(0xA0, tlv(0x02, [0x02])), tlv(0x02, serial), ecdsaSHA256, name, validity, name, spki)
        let signature = (try? key.signature(for: Data(tbs)).derRepresentation) ?? Data()
        return seq(tbs, ecdsaSHA256, tlv(0x03, [0x00] + Array(signature)))
    }
}

/// One side of the ECDH exchange.
struct CDPKeyExchange {
    let key = P256.KeyAgreement.PrivateKey()
    let nonce: UInt64 = UInt64.random(in: 1...UInt64.max)
    var x: [UInt8] { Array(key.publicKey.x963Representation.dropFirst().prefix(32)) }
    var y: [UInt8] { Array(key.publicKey.x963Representation.suffix(32)) }

    func secret(remoteX: [UInt8], remoteY: [UInt8]) throws -> [UInt8] {
        guard remoteX.count == 32, remoteY.count == 32,
              let pub = try? P256.KeyAgreement.PublicKey(x963Representation: Data([0x04] + remoteX + remoteY))
        else { throw DropError.security("invalid public key") }
        return CDPCryptor.deriveSecret(try key.sharedSecretFromKeyAgreement(with: pub))
    }
}

/// Makes a file name safe for Windows and for Morganizer's own downloads.
enum SafeName {
    static func file(_ raw: String) -> String {
        let base = (raw as NSString).lastPathComponent
        var out = ""
        for ch in base.unicodeScalars {
            switch ch {
            case "\u{0}"..."\u{1F}", "\"", "<", ">", "|", ":", "*", "?", "\\", "/": out.append("_")
            default: out.unicodeScalars.append(ch)
            }
        }
        out = out.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
        if out.isEmpty || out == "." || out == ".." { out = "file" }
        let reserved = ["CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
                        "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]
        let stem = (out as NSString).deletingPathExtension.uppercased()
        if reserved.contains(stem) { out = "_" + out }
        if out.utf8.count > 240 {
            let ext = (out as NSString).pathExtension
            var stemPart = (out as NSString).deletingPathExtension
            while (stemPart + "." + ext).utf8.count > 240 { stemPart.removeLast() }
            out = ext.isEmpty ? stemPart : stemPart + "." + ext
        }
        return out
    }

    /// Distinct names for a batch: "a.txt", "a (2).txt", …
    static func unique(_ names: [String]) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for n in names {
            var candidate = file(n), i = 2
            let stem = (candidate as NSString).deletingPathExtension, ext = (candidate as NSString).pathExtension
            while seen.contains(candidate.lowercased()) {
                candidate = ext.isEmpty ? "\(stem) (\(i))" : "\(stem) (\(i)).\(ext)"; i += 1
            }
            seen.insert(candidate.lowercased()); out.append(candidate)
        }
        return out
    }
}
