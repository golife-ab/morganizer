import AppKit
import Darwin
import Foundation

public protocol SystemProcessTerminating: AnyObject {
    func terminate(pid: Int32, kind: SystemProcessTermination) -> Bool
}

/// Asks a process to quit, or forces it to exit, using AppKit when the process is an app.
public final class DarwinSystemProcessTerminator: SystemProcessTerminating {
    public init() {}

    public func terminate(pid: Int32, kind: SystemProcessTermination) -> Bool {
        guard pid > 1 else { return false }
        if let application = NSRunningApplication(processIdentifier: pid) {
            switch kind {
            case .quit:
                return application.terminate()
            case .forceQuit:
                return application.forceTerminate()
            }
        }
        let signal: Int32
        switch kind {
        case .quit:
            signal = SIGTERM
        case .forceQuit:
            signal = SIGKILL
        }
        return kill(pid, signal) == 0
    }
}
