import Foundation
import CryptoKit
import CommonCrypto


// MARK: - Frames

/// Messages of the connection layer ("offline frames").
enum OfflineFrame {
    enum Kind { static let connectionRequest: UInt64 = 1, connectionResponse: UInt64 = 2, payload: UInt64 = 3, upgrade: UInt64 = 4, keepAlive: UInt64 = 5, disconnection: UInt64 = 6 }
    enum PayloadKind { static let bytes: UInt64 = 1, file: UInt64 = 2 }
    static let wifiLAN: UInt64 = 5

    /// OfflineFrame { version = V1, v1 { type, <field> { … } } }
    private static func make(_ type: UInt64, field: Int, _ build: (inout ProtoWriter) -> Void) -> [UInt8] {
        var w = ProtoWriter()
        w.uint(1, 1)
        w.message(2) { $0.uint(1, type); $0.message(field, build) }
        return w.bytes
    }

    static func connectionRequest(endpointID: String, name: String, info: [UInt8]) -> [UInt8] {
        make(Kind.connectionRequest, field: 2) { w in
            w.string(1, endpointID)
            w.string(2, name)
            w.int(4, Int64(Int32.random(in: .min ... .max)))
            w.uint(5, wifiLAN)  // the only medium a Mac can offer
            w.data(6, info)
            w.uint(8, UInt64(QuickShareSender.keepAlive * 1000))
            w.uint(9, UInt64(QuickShareSender.silence * 1000))
        }
    }
    static func connectionAccepted() -> [UInt8] {
        make(Kind.connectionResponse, field: 3) { w in
            w.uint(1, 0)
            w.uint(3, 1)                    // ACCEPT
            w.message(4) { $0.uint(1, 4) }  // Apple
        }
    }
    static func keepAlive(ack: Bool, sequence: UInt64) -> [UInt8] {
        make(Kind.keepAlive, field: 6) { $0.bool(1, ack); $0.uint(2, sequence) }
    }
    static func disconnection(ack: Bool = false) -> [UInt8] {
        make(Kind.disconnection, field: 7) { w in if ack { w.bool(1, true); w.bool(2, true) } }
    }
    static func upgradeFailed(medium: UInt64) -> [UInt8] {
        make(Kind.upgrade, field: 5) { w in w.uint(1, 5); w.message(2) { $0.uint(1, medium) } }
    }
    static func payloadCancelled(id: Int64, kind: UInt64, total: UInt64, offset: UInt64) -> [UInt8] {
        make(Kind.payload, field: 4) { w in
            w.uint(1, 2) // CONTROL
            w.message(2) { $0.int(1, id); $0.uint(2, kind); $0.uint(3, total) }
            w.message(4) { $0.uint(1, 2); $0.uint(2, offset) }
        }
    }

    /// Everything of a payload chunk except its `count` body bytes, which must
    /// follow directly. The body is the last field of every message around it.
    static func chunkPrefix(id: Int64, kind: UInt64, total: UInt64, offset: UInt64, last: Bool, count: Int) -> [UInt8] {
        var head = ProtoWriter()
        head.uint(1, 1) // DATA
        head.message(2) { $0.int(1, id); $0.uint(2, kind); $0.uint(3, total); $0.bool(4, false) }
        var chunk = ProtoWriter()
        chunk.uint(1, last ? 1 : 0)
        chunk.uint(2, offset)
        if count > 0 { chunk.header(3, length: count) }
        let chunkCount = chunk.bytes.count + count
        let transferCount = head.bytes.count + ProtoWriter.size(3, length: chunkCount)
        var w = ProtoWriter(capacity: 96)
        w.uint(1, 1)
        w.header(2, length: ProtoWriter.varintSize(1 << 3) + 1 + ProtoWriter.size(4, length: transferCount))
        w.uint(1, Kind.payload)
        w.header(4, length: transferCount)
        w.bytes += head.bytes
        w.header(3, length: chunkCount)
        w.bytes += chunk.bytes
        return w.bytes
    }
}

/// Messages of the sharing layer: who's asking, what's offered, what was decided.
enum SharingFrame {
    enum Kind { static let introduction: UInt64 = 1, response: UInt64 = 2, pairedKey: UInt64 = 3, pairedResult: UInt64 = 4, cancel: UInt64 = 6 }
    enum Answer { static let accept: UInt64 = 1, reject: UInt64 = 2, noSpace: UInt64 = 3, unsupported: UInt64 = 4, timedOut: UInt64 = 5 }

    struct File { let id: Int64, name: String, size: UInt64, mime: String, folder: String? }

    private static func make(_ type: UInt64, _ build: (inout ProtoWriter) -> Void = { _ in }) -> [UInt8] {
        var w = ProtoWriter()
        w.uint(1, 1)
        w.message(2) { $0.uint(1, type); build(&$0) }
        return w.bytes
    }

    /// Morganizer has no Google account, so the identity fields are random and the
    /// phone files the Mac under "someone nearby". After a scanned QR code, the
    /// signature proves this is the Mac that showed it.
    static func pairedKey(signature: [UInt8]?) -> [UInt8] {
        make(Kind.pairedKey) { w in
            w.message(4) { m in
                m.data(1, QuickShareKeys.random(72))
                m.data(2, QuickShareKeys.random(6))
                if let signature { m.data(4, signature) }
            }
        }
    }
    static func pairedResult() -> [UInt8] { make(Kind.pairedResult) { $0.message(5) { $0.uint(1, 3) } } } // UNABLE
    static func cancel() -> [UInt8] { make(Kind.cancel) }
    static func introduction(_ files: [File]) -> [UInt8] {
        make(Kind.introduction) { w in
            w.message(2) { intro in
                for f in files {
                    intro.message(1) { m in
                        m.string(1, f.name)
                        m.uint(2, type(mime: f.mime, name: f.name))
                        m.int(3, f.id)
                        m.uint(4, f.size)
                        m.string(5, f.mime)
                        m.int(6, f.id)
                        if let folder = f.folder { m.string(7, folder) }
                    }
                }
                intro.bool(6, true) // start_transfer
                intro.uint(8, 1)    // NEARBY_SHARE
            }
        }
    }

    /// Android picks the icon and the "Open" action from this.
    static func type(mime: String, name: String) -> UInt64 {
        if name.lowercased().hasSuffix(".apk") { return 3 }
        if mime.hasPrefix("image/") { return 1 }
        if mime.hasPrefix("video/") { return 2 }
        if mime.hasPrefix("audio/") { return 4 }
        if mime == "text/vcard" || mime == "text/x-vcard" { return 6 }
        if mime.hasPrefix("text/") || mime == "application/pdf" { return 5 }
        return 0
    }
}

