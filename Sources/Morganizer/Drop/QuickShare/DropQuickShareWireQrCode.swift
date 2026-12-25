import Foundation
import CryptoKit
import CommonCrypto


// MARK: - QR code

/// A one-time code on the Mac's screen. Scanning it makes a phone show itself
/// on the network, marked so that only this Mac recognises it, and lets the
/// Mac prove it's the one that was scanned.
struct QuickShareInvite {
    let url: URL
    let token: [UInt8]
    private let key: P256.Signing.PrivateKey
    private let nameKey: SymmetricKey

    init(key: P256.Signing.PrivateKey = .init()) {
        self.key = key
        // Two bytes of version, then the compressed public key. Its first byte
        // says which of the two possible points is meant; with the wrong one the
        // signature below fails, and the phone asks for confirmation again.
        let payload = [0, 0] + Array(key.publicKey.compressedRepresentation)
        url = URL(string: "https://quickshare.google/qrcode#key=" + Data(payload).base64URL)!
        token = QuickShareKeys.hkdf(payload, salt: [], info: Array("advertisingContext".utf8), count: 16)
        nameKey = SymmetricKey(data: QuickShareKeys.hkdf(payload, salt: [], info: Array("encryptionKey".utf8), count: 16))
    }

    enum Match: Equatable { case visible, hidden(name: String) }

    /// Whether this device scanned the code. A visible one repeats the token; a
    /// hidden one encrypts its name so that only the code's owner can read it.
    func match(_ advert: QuickShareAdvert) -> Match? {
        guard let data = advert.qrData else { return nil }
        if data == token, advert.name != nil { return .visible }
        guard data.count > 28, let box = try? AES.GCM.SealedBox(combined: Data(data)),
              let plain = try? AES.GCM.open(box, using: nameKey, authenticating: Data(token)),
              let name = QuickShareAdvert.clean(String(decoding: plain, as: UTF8.self)) else { return nil }
        return .hidden(name: name)
    }

    /// r‖s over the session's secret, so it can't be replayed to another phone.
    func signature(auth: [UInt8]) -> [UInt8]? { (try? key.signature(for: Data(auth))).map { Array($0.rawRepresentation) } }
}

