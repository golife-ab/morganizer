import Foundation
import Network
import Darwin
import CommonCrypto


// MARK: - NearShare sender

/// A file queued for sending, opened for positional reads.
final class DropSendFile: @unchecked Sendable {
    let url: URL
    let name: String
    let size: UInt64
    /// Where the file sat inside a dropped folder, for receivers that can
    /// rebuild folders ("Trip/Day 1").
    let folder: String?
    private let fd: Int32

    init(url: URL, name: String, folder: String? = nil) throws {
        self.url = url
        self.name = name
        self.folder = folder
        fd = open(url.path, O_RDONLY)
        guard fd >= 0 else { throw DropError.io("Couldn't open \(url.lastPathComponent).") }
        var st = stat()
        guard fstat(fd, &st) == 0, st.st_mode & S_IFMT == S_IFREG else { Darwin.close(fd); throw DropError.io("\(url.lastPathComponent) isn't a regular file.") }
        size = UInt64(st.st_size)
        _ = fcntl(fd, F_RDAHEAD, 1)
    }
    deinit { Darwin.close(fd) }

    /// Reads exactly `count` bytes at `offset` into `into`.
    func read(at offset: UInt64, count: Int, into buffer: UnsafeMutableRawBufferPointer) throws {
        var done = 0
        while done < count {
            let n = pread(fd, buffer.baseAddress! + done, count - done, off_t(offset) + off_t(done))
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { throw DropError.io("\(name) changed or became unreadable while sending.") }
            done += n
        }
    }
}

/// Sends files to one PC through Windows' Nearby sharing receiver.
final class NearShareSender: @unchecked Sendable {
    enum Event { case connecting, waitingForAcceptance, accepted, progress(UInt64), transportChanged(Bool), finished }

    private let session: CDPClientSession
    private let files: [DropSendFile]
    private var channel: UInt64 = 0
    private var sent: UInt64 = 0
    private var started = false
    private var finished = false
    private var finish: CheckedContinuation<Void, Error>?
    private var handshake: CheckedContinuation<Void, Error>?
    private let onEvent: (Event) -> Void
    private let maxBlob = 16 << 20

    /// Experimental: sends the next pieces before the PC asks for them, so it
    /// isn't left waiting for a round trip each time. Windows may not accept
    /// pieces it didn't ask for. If it ignores them, they're sent again as usual.
    var sendAhead = 0
    private(set) var aheadWorked: Bool?
    private struct Piece: Hashable { let id: UInt64, pos: UInt64, size: UInt64 }
    private var early: [Piece: UInt32] = [:]
    private var owed: [(Piece, UInt32)] = []
    private var lastRequest: (piece: Piece, messageID: UInt32)?
    private var requests = 0

    /// How the PC asks for data, to tell what limits the speed.
    private var gaps: [Double] = []
    private var repliedAt: DispatchTime?
    var pace: String? {
        session.q.sync {
            guard let size = lastRequest?.piece.size, gaps.count > 2 else { return nil }
            let mid = gaps.sorted()[gaps.count / 2] * 1000
            return "\(max(size, largest) / 1024) KB pieces, \(String(format: "%.1f", mid)) ms apart" + (sendAhead > 0 || aheadWorked != nil ? aheadWorked == true ? ", sent ahead" : ", couldn't send ahead" : "")
        }
    }
    private var largest: UInt64 = 0

    init(link: DropLink, identity: CDPIdentity, files: [DropSendFile], onEvent: @escaping (Event) -> Void) {
        session = CDPClientSession(link: link, identity: identity)
        self.files = files
        self.onEvent = onEvent
        session.onTransportChange = { [weak self] in self?.onEvent(.transportChanged(true)) }
    }

    var peerCertificate: [UInt8]? { session.hostCertificate }
    var peerName: String? { session.remoteName }
    var peerNetworkHost: String? { session.networkHost }
    var movedToWiFi: Bool { session.upgradedToTCP }

    func run(acceptTimeout: TimeInterval = 120) async throws {
        defer { session.close() }
        try await withTaskCancellationHandler {
            try await runSteps(acceptTimeout: acceptTimeout)
        } onCancel: {
            self.cancel()
        }
    }

    private func runSteps(acceptTimeout: TimeInterval) async throws {
        try Task.checkCancellation()
        onEvent(.connecting)
        try await session.connect()
        session.onClose = { [weak self] err in self?.fail(err ?? DropError.io("The connection closed.")) }

        // 1. Version handshake on the NearSharePlatform app.
        let operation = UUID()
        let hs = try await session.startChannel(appID: CDP.handshakeAppID, name: CDP.nearShareAppName) { [weak self] bytes in
            self?.onHandshake(bytes)
        }
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            session.q.async {
                self.handshake = c
                let set = ValueSet([("ControlMessage", .uint32(6)), ("MaxPlatformVersion", .uint32(1)),
                                    ("MinPlatformVersion", .uint32(1)), ("OperationId", .guid(operation))])
                self.session.sendAppNow(channel: hs, messageID: 0, body: set.encoded())
                self.session.q.asyncAfter(deadline: .now() + 10) {
                    if let h = self.handshake { self.handshake = nil; h.resume(throwing: DropError.timedOut("The PC didn't answer the sharing handshake.")) }
                }
            }
        }

        // 2. Open the transfer channel and offer the files.
        channel = try await session.startChannel(appID: operation.uuidString.uppercased(), name: CDP.nearShareAppName) { [weak self] bytes in
            self?.onTransfer(bytes)
        }
        onEvent(.waitingForAcceptance)
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                session.q.async {
                    guard !self.finished else { c.resume(throwing: DropError.cancelled); return }
                    self.finish = c
                    let total = self.files.reduce(UInt64(0)) { $0 + $1.size }
                    let set = ValueSet([("ControlMessage", .uint32(1)), ("DataKind", .uint32(2)), ("BytesToSend", .uint64(total)),
                                        ("FileCount", .uint32(UInt32(self.files.count))),
                                        ("ContentIds", .uint32Array((0..<UInt32(self.files.count)).map { $0 })),
                                        ("ContentSizes", .uint64Array(self.files.map(\.size))),
                                        ("FileNames", .stringArray(self.files.map(\.name)))])
                    self.session.sendAppNow(channel: self.channel, messageID: 10, body: set.encoded())
                    self.session.q.asyncAfter(deadline: .now() + acceptTimeout) {
                        if !self.started { self.fail(DropError.timedOut("Nobody accepted on the PC.")) }
                    }
                }
        }
    }

    /// Stops the transfer and tells Windows.
    func cancel() {
        session.q.async {
            guard !self.finished else { return }
            if self.channel != 0 {
                self.session.sendAppNow(channel: self.channel, messageID: 11, body: ValueSet([("ControlMessage", .uint32(5))]).encoded())
            }
            self.fail(DropError.cancelled)
        }
    }

    private func fail(_ e: Error) {
        session.q.async {
            guard !self.finished else { return }
            self.finished = true
            if let h = self.handshake { self.handshake = nil; h.resume(throwing: e) }
            if let f = self.finish { self.finish = nil; f.resume(throwing: e) }
            self.session.close()
        }
    }

    private func onHandshake(_ bytes: [UInt8]) {
        guard bytes.count >= 12, let set = try? ValueSet.decode(bytes, at: 12), let h = handshake else { return }
        handshake = nil
        if set.uint("VersionHandShakeResult") == 1 { h.resume() }
        else { h.resume(throwing: DropError.refused("This PC's version of Nearby sharing isn't supported.")) }
    }

    private func onTransfer(_ bytes: [UInt8]) {
        guard !finished else { return }
        do {
            guard bytes.count >= 12 else { throw DropError.truncated }
            var r = WireReader(bytes)
            _ = try r.u32(); _ = try r.u32()
            let messageID = try r.u32()
            let set = try ValueSet.decode(bytes, at: 12)
            switch set.uint("ControlMessage") {
            case 3: try serve(set, messageID: messageID)
            case 2:
                finished = true
                if sendAhead > 0, aheadWorked == nil { aheadWorked = true }
                onEvent(.finished)
                finish?.resume(); finish = nil
            case 5:
                fail(started ? DropError.refused("The PC stopped the transfer.") : DropError.declined)
            default: break
            }
        } catch {
            fail(error)
        }
    }

    /// Answers one FetchDataRequest straight from disk.
    private func serve(_ set: ValueSet, messageID: UInt32) throws {
        guard let id = set.uint("ContentId"), let pos = set.uint("BlobPosition"), let size = set.uint("BlobSize") else { throw DropError.malformed("data request") }
        guard id < UInt64(files.count) else { throw DropError.security("request for an unknown file") }
        let file = files[Int(id)]
        guard size <= UInt64(maxBlob), pos <= file.size, size <= file.size - pos else { throw DropError.security("request outside the file") }
        if !started { started = true; onEvent(.accepted) }
        let now = DispatchTime.now()
        if let repliedAt, gaps.count < 4096 { gaps.append(Double(now.uptimeNanoseconds - repliedAt.uptimeNanoseconds) / 1e9) }
        requests += 1; largest = max(largest, size)
        let piece = Piece(id: id, pos: pos, size: size)
        if early.removeValue(forKey: piece) == messageID {
            // Already on its way. If the PC goes quiet, it threw that away.
            owed.append((piece, messageID)); if owed.count > 32 { owed.removeFirst() }
            let seen = requests
            session.q.asyncAfter(deadline: .now() + 0.8) { [weak self] in self?.resendIfIgnored(seen) }
        } else {
            if !early.isEmpty { stopSendingAhead() }   // it asked for something else
            owed.removeAll()
            try reply(piece, messageID)
        }
        if sendAhead > 0, let last = lastRequest { try guess(after: piece, messageID, step: messageID &- last.messageID) }
        lastRequest = (piece, messageID)
        repliedAt = .now()
        sent += size
        onEvent(.progress(sent))
    }

    private func reply(_ p: Piece, _ messageID: UInt32) throws {
        let file = files[Int(p.id)], count = Int(p.size)
        let body = try NearShareSender.dataResponse(contentID: UInt32(p.id), position: p.pos, count: count) { buffer in
            try file.read(at: p.pos, count: count, into: buffer)
        }
        session.sendAppNow(channel: channel, messageID: messageID, body: body) { [weak self] err in
            if let err { self?.fail(err) }
        }
    }

    /// Sends what the PC should ask for next: the same size, straight after.
    private func guess(after p: Piece, _ messageID: UInt32, step: UInt32) throws {
        let end = files[Int(p.id)].size
        var pos = p.pos + p.size, id = messageID &+ step
        for _ in 0..<sendAhead where pos < end {
            let next = Piece(id: p.id, pos: pos, size: min(p.size, end - pos))
            if early[next] == nil { early[next] = id; try reply(next, id) }
            pos += next.size; id = id &+ step
        }
    }

    private func stopSendingAhead() { sendAhead = 0; early.removeAll(); aheadWorked = false }

    private func resendIfIgnored(_ seen: Int) {
        guard !finished else { return }
        guard requests == seen else { if aheadWorked == nil { aheadWorked = true }; return }
        let again = owed; owed.removeAll()
        guard !again.isEmpty else { return }
        stopSendingAhead()
        do { for (p, id) in again { try reply(p, id) } } catch { fail(error) }
    }

    /// FetchDataResponse, written field-by-field as Windows expects it:
    /// ControlMessage=4, ContentId, BlobPosition, DataBlob.
    static func dataResponse(contentID: UInt32, position: UInt64, count: Int, fill: (UnsafeMutableRawBufferPointer) throws -> Void) rethrows -> [UInt8] {
        var w = BondWriter(capacity: count + 160)
        w.field(.map, 1)
        w.map(4, key: .wstring, value: .structure)
        w.wstring("ControlMessage"); w.field(.int32, 0); w.int32(5); w.field(.uint32, 104); w.varint(4); w.end()
        w.wstring("ContentId"); w.field(.int32, 0); w.int32(5); w.field(.uint32, 104); w.varint(UInt64(contentID)); w.end()
        w.wstring("BlobPosition"); w.field(.int32, 0); w.int32(7); w.field(.uint64, 106); w.varint(position); w.end()
        w.wstring("DataBlob"); w.field(.int32, 0); w.int32(20); w.field(.list, 200); w.list(count, of: .uint8)
        let at = w.bytes.count
        w.bytes.append(contentsOf: repeatElement(0, count: count))
        try w.bytes.withUnsafeMutableBytes { raw in
            try fill(UnsafeMutableRawBufferPointer(rebasing: raw[at..<at + count]))
        }
        w.end()
        w.end()
        return w.bytes
    }
}
