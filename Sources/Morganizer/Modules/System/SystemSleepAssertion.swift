import Foundation
import IOKit.pwr_mgt

public protocol SleepAssertionControlling: AnyObject {
    var isHeld: Bool { get }
    func acquirePreventDisplaySleep() -> Bool
    func releasePreventDisplaySleep()
}

/// Holds `kIOPMAssertionTypePreventUserIdleDisplaySleep` while Prevent Sleep is on.
public final class SystemSleepAssertion: SleepAssertionControlling {
    public private(set) var isHeld = false
    private var assertionID: IOPMAssertionID = 0

    public init() {}

    deinit {
        releasePreventDisplaySleep()
    }

    public func acquirePreventDisplaySleep() -> Bool {
        if isHeld { return true }
        var identifier: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "NoDisplaySleepAssertion" as CFString,
            &identifier
        )
        guard status == kIOReturnSuccess else { return false }
        assertionID = identifier
        isHeld = true
        return true
    }

    public func releasePreventDisplaySleep() {
        guard isHeld else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isHeld = false
    }
}
