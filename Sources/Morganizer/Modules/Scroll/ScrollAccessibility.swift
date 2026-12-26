import ApplicationServices
import Foundation

public protocol ScrollAccessibilityTrustChecking: AnyObject {
    var isTrusted: Bool { get }
    func promptIfNeeded() -> Bool
}

public final class ScrollAccessibilityTrust: ScrollAccessibilityTrustChecking {
    public init() {}

    public var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    public func promptIfNeeded() -> Bool {
        if isTrusted { return true }
        let promptKey = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [promptKey: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}
