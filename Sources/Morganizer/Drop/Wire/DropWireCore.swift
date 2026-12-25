import Foundation
import CryptoKit
import CommonCrypto


enum DropError: LocalizedError, Equatable {
    case truncated
    case malformed(String)
    case security(String)
    case refused(String)
    case declined
    case cancelled
    case timedOut(String)
    case unreachable(String)
    case io(String)

    var errorDescription: String? {
        switch self {
        case .truncated: return "The other device sent an incomplete message."
        case .malformed(let s): return "Unexpected reply from the other device (\(s))."
        case .security(let s): return "The connection wasn't secure: \(s)."
        case .refused(let s): return s
        case .declined: return "Declined on the other device."
        case .cancelled: return "Cancelled."
        case .timedOut(let s): return s
        case .unreachable(let s): return s
        case .io(let s): return s
        }
    }
}

