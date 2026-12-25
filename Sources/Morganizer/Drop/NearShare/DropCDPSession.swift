import Foundation
import Network
import Darwin
import CommonCrypto


// MARK: - CDP client session

/// One encrypted CDP session with a Windows PC, from connect to close.
/// Everything runs on a private serial queue.
final class CDPClientSession: @unchecked Sendable {
    let q = DispatchQueue(label: "app.morganizer.drop.session", qos: .userInitiated, autoreleaseFrequency: .workItem)
    let identity: CDPIdentity
    private(set) var link: DropLink
    private var assemblers: [ObjectIdentifier: FrameAssembler] = [:]

    private let localID = UInt32.random(in: 1...0x7fff_ffff)
    private var remoteID: UInt32 = 0
    private var sessionID: UInt64 { UInt64(remoteID) << 32 | UInt64(localID) }
    private var sequence: UInt32 = 0
    private var requestCounter: UInt64 = 0

    private let exchange = CDPKeyExchange()
    private var cryptor: CDPCryptor?
    private var hostNonce: UInt64 = 0
    private(set) var hostCertificate: [UInt8]?
    private var hostCapabilities: UInt64 = 0
    private(set) var remoteName: String?
    private(set) var upgradedToTCP = false
    /// The PC's network address, once known (TCP session or after an upgrade).
    var networkHost: String? { link.isBluetooth ? nil : link.remoteHost }

    private var connectWaiter: CheckedContinuation<Void, Error>?
    private var channelWaiters: [UInt64: CheckedContinuation<UInt64, Error>] = [:]
    private var channelHandlers: [UInt64: ([UInt8]) -> Void] = [:]
    private var pendingFragments: [UInt32: (count: Int, parts: [Int: [UInt8]])] = [:]
    private var upgrade: UpgradeAttempt?
    private(set) var closed = false
    var onClose: ((Error?) -> Void)?
    var onTransportChange: (() -> Void)?

    init(link: DropLink, identity: CDPIdentity) {
        self.link = link
        self.identity = identity
    }

    // MARK: connect

    /// Runs the CDP connect + authentication handshake.
    func connect(timeout: TimeInterval = 8) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            q.async {
                self.connectWaiter = cont
                self.attach(self.link)
                var h = CDPHeader(type: .connect)
                h.extra = [CDPHeader.bigEndianExtra(0x81, 0x7000_0003, bytes: 4),   // channel host settings
                           CDPHeader.bigEndianExtra(0x82, 0x1f, bytes: 8),          // peer capabilities: all
                           CDPHeader.bigEndianExtra(0x83, 7, bytes: 8)]             // transport upgrade supported
                var p = WireWriter()
                p.i16(1); p.u8(CDPConnectType.connectRequest.rawValue)    // proximal mode
                p.u8(0); p.u16(UInt16(CDP.hmacSize)); p.u64(self.exchange.nonce); p.u32(UInt32(CDP.fragmentSize))
                p.lengthPrefixed(self.exchange.x); p.lengthPrefixed(self.exchange.y)
                self.sendRaw(h, p.bytes)
                self.q.asyncAfter(deadline: .now() + timeout) {
                    self.failConnect(DropError.timedOut("The PC didn't respond. Check that Nearby sharing is on and set to Everyone nearby."))
                }
            }
        }
    }

    private func attach(_ link: DropLink) {
        assemblers[ObjectIdentifier(link)] = FrameAssembler()
        link.start(queue: q, onData: { [weak self, weak link] bytes in
            guard let self, let link else { return }
            self.receive(bytes, on: link)
        }, onClose: { [weak self, weak link] error in
            guard let self, let link else { return }
            if link === self.link { self.shutdown(error ?? DropError.io("The connection closed.")) }
        })
    }

    private func failConnect(_ e: Error) {
        guard let w = connectWaiter else { return }
        connectWaiter = nil
        w.resume(throwing: e)
        shutdown(e)
    }

    // MARK: send

    /// Sends one message; encrypted once keys exist. Session messages bigger
    /// than a fragment are split, each fragment sealed separately.
    private func sendRaw(_ header: CDPHeader, _ payload: [UInt8], via target: DropLink? = nil, completion: ((Error?) -> Void)? = nil) {
        let out = target ?? link
        var h = header
        h.sessionID = sessionID
        guard let cryptor else {
            out.send(h.encoded(totalLength: h.size + payload.count) + payload) { completion?($0) }
            return
        }
        let size = CDP.fragmentSize
        if payload.count <= size {
            out.send(cryptor.seal(h, payload: payload)) { completion?($0) }
            return
        }
        let count = (payload.count + size - 1) / size
        h.fragmentCount = UInt16(count)
        var wire: [UInt8] = []
        wire.reserveCapacity(payload.count + count * (h.size + 64))
        payload.withUnsafeBufferPointer { buf in
            for i in 0..<count {
                h.fragmentIndex = UInt16(i)
                let lo = i * size, hi = min(payload.count, lo + size)
                wire += cryptor.seal(h, payload: Array(buf[lo..<hi]))
            }
        }
        out.send(wire) { completion?($0) }
    }

    private func nextSequence() -> UInt32 { sequence &+= 1; return sequence }

    /// Replies reuse the header of the message being answered, as Windows does.
    private func reply(to received: CDPHeader, _ type: CDPConnectType, _ body: [UInt8], via target: DropLink? = nil) {
        var h = received
        h.flags = 0
        h.fragmentIndex = 0; h.fragmentCount = 1
        var p = WireWriter(capacity: body.count + 3)
        p.i16(1); p.u8(type.rawValue); p.raw(body)
        sendRaw(h, p.bytes, via: target)
    }

    private func sendConnect(_ type: CDPConnectType, _ body: [UInt8], via target: DropLink? = nil) {
        var p = WireWriter(capacity: body.count + 3)
        p.i16(1); p.u8(type.rawValue); p.raw(body)
        sendRaw(CDPHeader(type: .connect), p.bytes, via: target)
    }

    private func authPayload() -> [UInt8] {
        var w = WireWriter()
        w.lengthPrefixed(identity.certificate)
        w.lengthPrefixed(identity.thumbprint(hostNonce: hostNonce, clientNonce: exchange.nonce))
        return w.bytes
    }

    // MARK: receive

    private func receive(_ bytes: [UInt8], on source: DropLink) {
        guard !closed else { return }
        let key = ObjectIdentifier(source)
        var asm = assemblers[key] ?? FrameAssembler()
        let frames = asm.push(bytes)
        assemblers[key] = asm
        for frame in frames {
            do {
                guard !frame.isEmpty else { throw DropError.malformed("framing") }
                try handle(frame, from: source)
            } catch {
                if connectWaiter != nil { failConnect(error) } else { shutdown(error) }
                return
            }
            if closed { return }
        }
    }

    private func handle(_ frame: [UInt8], from source: DropLink) throws {
        let (header, headerSize) = try CDPHeader.parse(frame)
        guard Int(header.length) == frame.count else { throw DropError.malformed("length") }
        if header.sessionID & CDP.hostFlag != 0 {
            let local = UInt32(header.sessionID & 0x7fff_ffff)
            guard local == localID || local == 0 else { throw DropError.security("unexpected session") }
            let remote = UInt32(header.sessionID >> 32)
            if remoteID == 0 { remoteID = remote } else if remote != remoteID { throw DropError.security("session changed") }
        }
        let body: [UInt8]
        if header.flags & CDP.flagEncrypted != 0 {
            guard let cryptor else { throw DropError.security("encrypted message before keys") }
            body = try cryptor.open(header, headerBytes: Array(frame[0..<headerSize]), body: frame[headerSize...])
        } else {
            // After the key exchange, only encrypted messages are accepted.
            guard cryptor == nil || header.type == .connect && upgrade != nil else { throw DropError.security("unencrypted message") }
            body = Array(frame[headerSize...])
        }
        switch header.type {
        case .connect: try handleConnect(header, body, from: source)
        case .control: try handleControl(header, body)
        case .session: try handleSession(header, body)
        case .disconnect: shutdown(DropError.io("The PC closed the connection."))
        default: break // acks, reliability responses
        }
    }

    private func handleConnect(_ header: CDPHeader, _ body: [UInt8], from source: DropLink) throws {
        var r = WireReader(body)
        _ = try r.i16()
        guard let type = CDPConnectType(rawValue: try r.u8()) else { return }
        switch type {
        case .connectResponse:
            guard cryptor == nil else { throw DropError.security("repeated key exchange") }
            if let caps = header.extra(0x82), caps.count == 8 { hostCapabilities = caps.reduce(0) { $0 << 8 | UInt64($1) } }
            let result = try r.u8()
            guard result == 0 || result == 1 else {
                throw DropError.refused(result == 3 ? "The PC isn't accepting shares from this Mac. Set Nearby sharing to Everyone nearby." : "The PC refused the connection.")
            }
            _ = try r.u16()                      // hmac size
            hostNonce = try r.u64()
            _ = try r.u32()                      // fragment size
            let x = try r.lengthPrefixed(), y = try r.lengthPrefixed()
            cryptor = try CDPCryptor(secret: exchange.secret(remoteX: x, remoteY: y))
            reply(to: header, .deviceAuthRequest, authPayload())
        case .deviceAuthResponse, .userDeviceAuthResponse:
            let cert = try r.lengthPrefixed(), sig = try r.lengthPrefixed()
            guard CDPIdentity.verify(certificate: cert, signature: sig, hostNonce: hostNonce, clientNonce: exchange.nonce) else {
                throw DropError.security("the PC's signature didn't verify")
            }
            hostCertificate = cert
            if type == .deviceAuthResponse {
                reply(to: header, .userDeviceAuthRequest, authPayload())
            } else if link.isBluetooth && upgrade == nil {
                // Always ask, as the reference client does: some Windows 11
                // builds don't set the upgrade bit in their capabilities yet
                // still accept the upgrade. A refusal costs one round trip.
                beginUpgrade(after: header)
            } else {
                reply(to: header, .authDoneRequest, [])
            }
        case .authDoneResponse:
            let result = try r.u8()
            guard result <= 1 else { throw DropError.refused("The PC didn't accept this Mac (code \(result)).") }
            sendDeviceInfo()
            if let w = connectWaiter { connectWaiter = nil; w.resume() }
        case .deviceInfoMessage:
            let json = try r.string()
            if let obj = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any], let name = obj["name"] as? String {
                remoteName = name
            }
            reply(to: header, .deviceInfoResponseMessage, [])
        case .upgradeResponse, .upgradeFinalizationResponse, .transportConfirmation, .upgradeFailure:
            try handleUpgrade(type, header, &r, from: source)
        case .connectFailure:
            throw DropError.refused("The PC ended the connection.")
        default: break
        }
    }

    private func sendDeviceInfo() {
        let name = identity.name
        let hint = DropDeviceInfo.deduplicationHint(name: name)
        var endpoints: [[String: Any]] = []
        if let ip = DropNetwork.primaryIPv4() { endpoints.append(["endpointType": 2, "host": ip, "service": "\(CDP.tcpPort)"]) }
        let info: [String: Any] = ["DeduplicationHint": hint, "connectionModes": 1, "deviceId": hint,
                                   "endpoints": endpoints, "name": name, "type": DropDeviceInfo.cdpDeviceType]
        let json = (try? JSONSerialization.data(withJSONObject: info)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        var w = WireWriter(); w.string(json)
        sendConnect(.deviceInfoMessage, w.bytes)
    }

    // MARK: Bluetooth → Wi-Fi upgrade

    private struct UpgradeAttempt {
        let id: [UInt8]
        let header: CDPHeader
        var newLink: DropLink?
    }

    /// Over Bluetooth, ask Windows for its TCP endpoints so the transfer can
    /// move to Wi-Fi/Ethernet. If that fails the session stays on Bluetooth.
    private func beginUpgrade(after header: CDPHeader) {
        var id = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, 16, &id)
        upgrade = UpgradeAttempt(id: id, header: header)
        var w = WireWriter()
        w.raw(id); w.u16(1); w.u16(2); w.u32(0)          // one endpoint kind: TCP
        sendConnect(.upgradeRequest, w.bytes)
        q.asyncAfter(deadline: .now() + 8) { [weak self] in self?.finishUpgrade(success: false) }
    }

    private func handleUpgrade(_ type: CDPConnectType, _ header: CDPHeader, _ r: inout WireReader, from source: DropLink) throws {
        guard upgrade != nil else { return }
        switch type {
        case .upgradeResponse:
            let n = Int(try r.u16())
            var hosts: [(String, UInt16)] = []
            for _ in 0..<n {
                let host = try r.string(), service = try r.string(), kind = try r.u16()
                if kind == 2, let port = UInt16(service), !host.isEmpty { hosts.append((host, port)) }
            }
            hosts = Self.rankUpgradeHosts(hosts)
            guard !hosts.isEmpty else { finishUpgrade(success: false); return }
            Task { [weak self] in
                guard let self else { return }
                let link = await Self.firstReachable(hosts, queue: self.q)
                self.q.async {
                    guard self.upgrade != nil, let link else { self.finishUpgrade(success: false); return }
                    self.upgrade?.newLink = link
                    self.attach(link)
                    var w = WireWriter(); w.u16(1); w.u16(2); w.u32(0)
                    self.sendConnect(.upgradeFinalization, w.bytes)
                }
            }
        case .upgradeFinalizationResponse:
            guard let attempt = upgrade, let newLink = attempt.newLink else { return }
            sendConnect(.transportRequest, attempt.id, via: newLink)
        case .transportConfirmation:
            guard let attempt = upgrade, let newLink = attempt.newLink, source === newLink else { return }
            guard try r.take(16) == attempt.id else { return }
            let old = link
            link = newLink
            upgradedToTCP = true
            assemblers[ObjectIdentifier(old)] = nil
            old.close()
            onTransportChange?()
            finishUpgrade(success: true)
        case .upgradeFailure:
            finishUpgrade(success: false)
        default: break
        }
    }

    private func finishUpgrade(success: Bool) {
        guard let attempt = upgrade else { return }
        upgrade = nil
        if !success, let l = attempt.newLink { assemblers[ObjectIdentifier(l)] = nil; l.close() }
        reply(to: attempt.header, .authDoneRequest, [])
    }

    /// Windows lists every adapter it has. On Windows 11 that often means
    /// WSL / Hyper-V / VPN adapters come before the real Wi-Fi one, so
    /// addresses on the Mac's own subnet go first, then ordinary private
    /// IPv4, then the rest. Link-local addresses can't be reached from the Mac.
    static func rankUpgradeHosts(_ hosts: [(String, UInt16)], mac: [DropNetwork.Interface] = DropNetwork.interfaces()) -> [(String, UInt16)] {
        func v4(_ s: String) -> [UInt8]? {
            let parts = s.split(separator: ".").compactMap { UInt8($0) }
            return parts.count == 4 && s.split(separator: ".").count == 4 ? parts : nil
        }
        let macNets: [[UInt8]] = mac.compactMap { v4($0.address).map { Array($0.prefix(3)) } }
        func rank(_ h: String) -> Int? {
            if h.contains("%") || h.lowercased().hasPrefix("fe80") { return nil }
            guard let a = v4(h) else { return 5 }                      // IPv6
            if a[0] == 169 && a[1] == 254 || a[0] == 127 || a[0] == 0 { return nil }
            if macNets.contains(Array(a.prefix(3))) { return 0 }
            if a[0] == 192 && a[1] == 168 || a[0] == 10 { return 1 }
            if a[0] == 172 && (16...31).contains(a[1]) { return 3 }   // often WSL / Hyper-V
            return 2
        }
        var seen = Set<String>()
        return hosts.enumerated()
            .compactMap { i, h in rank(h.0).map { (r: $0, i: i, h: h) } }
            .filter { seen.insert("\($0.h.0):\($0.h.1)").inserted }
            .sorted { ($0.r, $0.i) < ($1.r, $1.i) }
            .map(\.h)
    }

    private static func firstReachable(_ hosts: [(String, UInt16)], queue: DispatchQueue) async -> DropLink? {
        await withTaskGroup(of: DropLink?.self) { group in
            for (h, p) in hosts.prefix(10) {
                group.addTask { try? await TCPLink.connect(host: h, port: p, timeout: 2.5, queue: queue) }
            }
            var winner: DropLink?
            for await link in group {
                if winner == nil, let link { winner = link } else { link?.close() }
            }
            return winner
        }
    }

    // MARK: channels

    /// Opens an app channel ("StartChannelRequest") and returns its id.
    func startChannel(appID: String, name: String, handler: @escaping ([UInt8]) -> Void) async throws -> UInt64 {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<UInt64, Error>) in
            q.async {
                guard !self.closed else { cont.resume(throwing: DropError.io("The connection closed.")); return }
                self.requestCounter &+= 1
                let rid = self.requestCounter
                self.channelWaiters[rid] = cont
                var h = CDPHeader(type: .control)
                h.sequence = self.nextSequence()
                h.requestID = rid
                var p = WireWriter()
                p.u8(0)                                // StartChannelRequest
                p.string(appID); p.string(name); p.i16(0); p.string("")
                self.pendingHandlers[rid] = handler
                self.sendRaw(h, p.bytes)
                self.q.asyncAfter(deadline: .now() + 10) {
                    self.pendingHandlers[rid] = nil
                    if let w = self.channelWaiters.removeValue(forKey: rid) { w.resume(throwing: DropError.timedOut("The PC didn't open the sharing channel.")) }
                }
            }
        }
    }
    private var pendingHandlers: [UInt64: ([UInt8]) -> Void] = [:]

    private func handleControl(_ header: CDPHeader, _ body: [UInt8]) throws {
        var r = WireReader(body)
        guard try r.u8() == 1 else { return }       // StartChannelResponse
        let result = try r.u8()
        let channel = try r.u64()
        guard let rid = header.replyTo, let waiter = channelWaiters.removeValue(forKey: rid) else { return }
        let handler = pendingHandlers.removeValue(forKey: rid)
        guard result == 0 else {
            waiter.resume(throwing: DropError.refused(result == 1 ? "The PC refused the share." : "The PC couldn't start Nearby sharing (code \(result)).")); return
        }
        channelHandlers[channel] = handler
        waiter.resume(returning: channel)
    }

    private func handleSession(_ header: CDPHeader, _ body: [UInt8]) throws {
        var message = body
        if header.fragmentCount > 1 {
            var entry = pendingFragments[header.sequence] ?? (Int(header.fragmentCount), [:])
            guard Int(header.fragmentIndex) < entry.count, entry.parts.count < 4096 else { throw DropError.malformed("fragment") }
            entry.parts[Int(header.fragmentIndex)] = body
            guard entry.parts.count == entry.count else { pendingFragments[header.sequence] = entry; return }
            pendingFragments[header.sequence] = nil
            message = (0..<entry.count).flatMap { entry.parts[$0] ?? [] }
        }
        channelHandlers[header.channelID]?(message)
    }

    /// Sends an app message: [fragment count, index, message id] + Bond body.
    func sendApp(channel: UInt64, messageID: UInt32, body: [UInt8], completion: ((Error?) -> Void)? = nil) {
        q.async { self.sendAppNow(channel: channel, messageID: messageID, body: body, completion: completion) }
    }

    /// Same as sendApp, but must already be on the session queue.
    func sendAppNow(channel: UInt64, messageID: UInt32, body: [UInt8], completion: ((Error?) -> Void)? = nil) {
        guard !closed else { completion?(DropError.io("The connection closed.")); return }
        var h = CDPHeader(type: .session)
        h.channelID = channel
        h.sequence = nextSequence()
        h.extra = [(2, CorrelationVector.make())]
        var p = WireWriter(capacity: body.count + 12)
        p.u32(1); p.u32(0); p.u32(messageID); p.raw(body)
        sendRaw(h, p.bytes, completion: completion)
    }

    func close() { q.async { self.shutdown(nil) } }

    private func shutdown(_ error: Error?) {
        guard !closed else { return }
        closed = true
        if let w = connectWaiter { connectWaiter = nil; w.resume(throwing: error ?? DropError.cancelled) }
        for (_, w) in channelWaiters { w.resume(throwing: error ?? DropError.cancelled) }
        channelWaiters.removeAll()
        upgrade?.newLink?.close()
        link.close()
        onClose?(error)
        onClose = nil
        channelHandlers.removeAll()
    }
}

