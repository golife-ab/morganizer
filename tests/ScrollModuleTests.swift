import SwiftUI
import XCTest
@testable import MorganizerLib

private final class FakeScrollTap: ScrollEventTapping {
    private(set) var isTapping = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    var startSucceeds = true

    func start() -> Bool {
        startCount += 1
        guard startSucceeds else { return false }
        isTapping = true
        return true
    }

    func stop() {
        if isTapping {
            stopCount += 1
        }
        isTapping = false
    }
}

private final class FakeScrollAccessibility: ScrollAccessibilityTrustChecking {
    var isTrusted = true
    var promptResult = true
    private(set) var promptCount = 0

    func promptIfNeeded() -> Bool {
        promptCount += 1
        if promptResult {
            isTrusted = true
        }
        return isTrusted
    }
}

final class MouseScrollInversionTests: XCTestCase {
    func testDiscreteWheelClassifiesAsMouse() {
        let metadata = mouseWheel(delta: 1)
        XCTAssertEqual(MouseScrollInversion.classify(metadata), .mouseWheel)
    }

    func testContinuousScrollClassifiesAsTrackpad() {
        var metadata = mouseWheel(delta: 3)
        metadata.isContinuous = true
        XCTAssertEqual(MouseScrollInversion.classify(metadata), .trackpadOrGesture)
    }

    func testPhasedScrollClassifiesAsTrackpadEvenIfNotContinuous() {
        var metadata = mouseWheel(delta: 2)
        metadata.scrollPhase = 1
        XCTAssertEqual(MouseScrollInversion.classify(metadata), .trackpadOrGesture)
    }

    func testMomentumScrollClassifiesAsTrackpad() {
        var metadata = mouseWheel(delta: 2)
        metadata.momentumPhase = 2
        XCTAssertEqual(MouseScrollInversion.classify(metadata), .trackpadOrGesture)
    }

    func testInvertOffLeavesMouseDeltasUnchanged() {
        let metadata = mouseWheel(delta: 4, point: 12, fixed: 1.2)
        XCTAssertEqual(
            MouseScrollInversion.transform(metadata, invertEnabled: false),
            metadata
        )
    }

    func testInvertOnNegatesVerticalMouseDeltas() {
        let metadata = mouseWheel(delta: 4, point: 12, fixed: 1.2)
        let inverted = MouseScrollInversion.transform(metadata, invertEnabled: true)
        XCTAssertEqual(inverted.deltaAxis1, -4)
        XCTAssertEqual(inverted.pointDeltaAxis1, -12)
        XCTAssertEqual(inverted.fixedPtDeltaAxis1, -1.2)
        XCTAssertEqual(inverted.isContinuous, metadata.isContinuous)
        XCTAssertEqual(inverted.scrollPhase, metadata.scrollPhase)
    }

    func testInvertOnLeavesTrackpadDeltasUnchanged() {
        var metadata = mouseWheel(delta: 5, point: 20, fixed: 2.0)
        metadata.isContinuous = true
        metadata.scrollPhase = 2
        XCTAssertEqual(
            MouseScrollInversion.transform(metadata, invertEnabled: true),
            metadata
        )
    }

    func testNegateHandlesInt64Min() {
        XCTAssertEqual(MouseScrollInversion.negate(.min), .max)
        XCTAssertEqual(MouseScrollInversion.negate(-3), 3)
    }

    private func mouseWheel(
        delta: Int64,
        point: Int64 = 0,
        fixed: Double = 0
    ) -> ScrollWheelMetadata {
        ScrollWheelMetadata(
            isContinuous: false,
            deltaAxis1: delta,
            pointDeltaAxis1: point == 0 ? delta : point,
            fixedPtDeltaAxis1: fixed == 0 ? Double(delta) : fixed
        )
    }
}

final class ScrollModuleTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        suiteName = "morganizer.scroll.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        suiteName = nil
        defaults = nil
    }

    func testInvertDefaultsOffAndDoesNotStartTap() {
        let tap = FakeScrollTap()
        let module = makeModule(tap: tap)
        XCTAssertFalse(module.invertMouseScroll)
        module.start()
        XCTAssertEqual(tap.startCount, 0)
        XCTAssertFalse(tap.isTapping)
        module.stop()
    }

    func testEnablingInvertStartsTapWhenTrusted() {
        let tap = FakeScrollTap()
        let module = makeModule(tap: tap)
        module.start()
        module.setInvertMouseScroll(true)
        XCTAssertTrue(module.invertMouseScroll)
        XCTAssertEqual(tap.startCount, 1)
        XCTAssertTrue(tap.isTapping)
        XCTAssertFalse(module.accessibilityNeeded)
        module.stop()
        XCTAssertFalse(tap.isTapping)
    }

    func testDisablingInvertStopsTap() {
        let tap = FakeScrollTap()
        let module = makeModule(tap: tap)
        module.start()
        module.setInvertMouseScroll(true)
        module.setInvertMouseScroll(false)
        XCTAssertFalse(tap.isTapping)
        XCTAssertGreaterThanOrEqual(tap.stopCount, 1)
        module.stop()
    }

    func testMissingAccessibilityDoesNotStartTap() {
        let tap = FakeScrollTap()
        let accessibility = FakeScrollAccessibility()
        accessibility.isTrusted = false
        accessibility.promptResult = false
        let module = makeModule(tap: tap, accessibility: accessibility)
        module.start()
        module.setInvertMouseScroll(true)
        XCTAssertTrue(module.invertMouseScroll)
        XCTAssertTrue(module.accessibilityNeeded)
        XCTAssertEqual(tap.startCount, 0)
        XCTAssertFalse(tap.isTapping)
        XCTAssertGreaterThanOrEqual(accessibility.promptCount, 1)
        module.stop()
    }

    func testInvertPreferencePersistsAcrossReload() {
        let first = makeModule(tap: FakeScrollTap())
        first.setInvertMouseScroll(true)
        XCTAssertEqual(defaults.object(forKey: ScrollModule.invertMouseDefaultsKey) as? Bool, true)

        let reloaded = makeModule(tap: FakeScrollTap())
        XCTAssertTrue(reloaded.invertMouseScroll)
    }

    func testModuleRunsOutsideExpandedIsland() {
        XCTAssertTrue(ScrollModule().runsOutsideExpandedIsland)
    }

    private func makeModule(
        tap: FakeScrollTap,
        accessibility: FakeScrollAccessibility = FakeScrollAccessibility()
    ) -> ScrollModule {
        ScrollModule(tap: tap, accessibility: accessibility, defaults: defaults)
    }
}
