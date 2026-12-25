import Foundation
import Network
import Darwin
import CommonCrypto


protocol DropLink: AnyObject {
    var isBluetooth: Bool { get }
    var remoteHost: String { get }
    func start(queue: DispatchQueue, onData: @escaping ([UInt8]) -> Void, onClose: @escaping (Error?) -> Void)
    func send(_ bytes: [UInt8], completion: @escaping (Error?) -> Void)
    func close()
}

final class TCPLink: DropLink, @unchecked Sendable {
    let connection: NWConnection
    let remoteHost: String
    var isBluetooth: Bool { false }
    private var closed = false

    private init(endpoint: NWEndpoint, host: String) {
        remoteHost = host
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.connectionTimeout = 5
        let params = NWParameters(tls: nil, tcp: tcp)
        params.serviceClass = .responsiveData
        connection = NWConnection(to: endpoint, using: params)
    }

    /// Opens a TCP connection, failing after `timeout` seconds.
    static func connect(host: String, port: UInt16, timeout: TimeInterval, queue: DispatchQueue) async throws -> TCPLink {
        try await connect(to: .hostPort(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port)!), name: host, timeout: timeout, queue: queue,
                          refused: "The PC refused the connection. Is Nearby sharing turned on?")
    }

    /// The same for any endpoint, such as a Bonjour service. `name` is what
    /// error messages call the other device.
    static func connect(to endpoint: NWEndpoint, name host: String, timeout: TimeInterval, queue: DispatchQueue, refused: String) async throws -> TCPLink {
        let link = TCPLink(endpoint: endpoint, host: host)
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            let once = OnceFlag()
            @Sendable func finish(_ r: Result<Void, Error>) {
                guard once.claim() else { return }
                link.connection.stateUpdateHandler = nil
                cont.resume(with: r)
            }
            link.connection.stateUpdateHandler = { state in
                switch state {
                case .ready: finish(.success(()))
                case .failed(let e): finish(.failure(DropError.unreachable("Couldn't reach \(host) (\(e.localizedDescription)).")))
                case .waiting(let e):
                    if case .posix(let code) = e, code == .ECONNREFUSED { link.connection.cancel(); finish(.failure(DropError.refused(refused))) }
                case .cancelled: finish(.failure(DropError.cancelled))
                default: break
                }
            }
            link.connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) {
                if !once.claimed { link.connection.cancel(); finish(.failure(DropError.timedOut("\(host) didn't answer in time."))) }
            }
        }
        return link
    }

    func start(queue: DispatchQueue, onData: @escaping ([UInt8]) -> Void, onClose: @escaping (Error?) -> Void) {
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed(let e): self?.closed = true; onClose(e)
            case .cancelled: self?.closed = true; onClose(nil)
            default: break
            }
        }
        func pump() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 18) { [weak self] data, _, complete, error in
                if let data, !data.isEmpty { onData([UInt8](data)) }
                if let error { onClose(error); return }
                if complete { onClose(nil); return }
                if self?.closed == false { pump() }
            }
        }
        pump()
    }

    func send(_ bytes: [UInt8], completion: @escaping (Error?) -> Void) {
        connection.send(content: Data(bytes), completion: .contentProcessed { completion($0) })
    }

    /// Flushes anything still queued, sends FIN, then tears down.
    func close() {
        guard !closed else { return }
        closed = true
        let c = connection
        guard c.state == .ready else { c.cancel(); return }
        c.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { _ in c.cancel() })
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { c.cancel() }
    }
}

/// A thread-safe "only once" latch.
final class OnceFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    var claimed: Bool { lock.lock(); defer { lock.unlock() }; return done }
    func claim() -> Bool { lock.lock(); defer { lock.unlock() }; if done { return false }; done = true; return true }
}

/// Splits a byte stream into CDP messages (the length is in the header).
struct FrameAssembler {
    private var buffer: [UInt8] = []
    private var start = 0
    mutating func push(_ bytes: [UInt8]) -> [[UInt8]] {
        buffer += bytes
        var frames: [[UInt8]] = []
        while buffer.count - start >= 4 {
            let len = Int(buffer[start + 2]) << 8 | Int(buffer[start + 3])
            guard len >= CDPHeader.fixedSize + 2 else { frames.append([]); buffer.removeAll(); start = 0; break } // corrupt stream
            guard buffer.count - start >= len else { break }
            frames.append(Array(buffer[start..<start + len]))
            start += len
        }
        if start > 0 && start == buffer.count { buffer.removeAll(keepingCapacity: true); start = 0 }
        else if start > 1 << 20 { buffer.removeFirst(start); start = 0 }
        return frames
    }
}

