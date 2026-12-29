import AppKit
import SwiftUI
import XCTest
@testable import MorganizerLib

final class IslandChromeMaskTests: XCTestCase {
    func testUnchangedPanelFrameDoesNotNeedADisplayPass() {
        let frame = NSRect(x: 574, y: 758, width: 132, height: 35)
        XCTAssertFalse(IslandPanelFrame.needsUpdate(current: frame, target: frame))
        XCTAssertTrue(
            IslandPanelFrame.needsUpdate(
                current: frame,
                target: NSRect(x: 322, y: 525, width: 636, height: 268)
            )
        )
    }

    func testUnchangedPanelApplyInputsDoNotNeedALayoutPass() {
        let screen = plainGeometry()
        let frame = NSRect(x: 574, y: 758, width: 132, height: 35)
        XCTAssertFalse(
            IslandPanelFrame.needsApply(
                currentFrame: frame,
                targetFrame: frame,
                currentGeometry: screen,
                nextGeometry: screen,
                currentChrome: .dynamicIsland,
                nextChrome: .dynamicIsland,
                currentExpanded: false,
                nextExpanded: false,
                currentLiveActivity: false,
                nextLiveActivity: false
            )
        )
        XCTAssertTrue(
            IslandPanelFrame.needsApply(
                currentFrame: frame,
                targetFrame: frame,
                currentGeometry: screen,
                nextGeometry: screen,
                currentChrome: .dynamicIsland,
                nextChrome: .dynamicIsland,
                currentExpanded: false,
                nextExpanded: true,
                currentLiveActivity: false,
                nextLiveActivity: false
            )
        )
    }

    func testUnchangedMaskInputsDoNotNeedRebuild() {
        let screen = plainGeometry()
        let inputs = IslandChromeMask.Inputs(
            bounds: CGRect(x: 0, y: 0, width: 132, height: 35),
            screen: screen,
            expanded: false,
            liveActivity: false,
            flipped: true,
            chrome: .dynamicIsland
        )
        XCTAssertTrue(IslandChromeMask.needsRebuild(previous: nil, next: inputs))
        XCTAssertFalse(IslandChromeMask.needsRebuild(previous: inputs, next: inputs))

        var expanded = inputs
        expanded.expanded = true
        XCTAssertTrue(IslandChromeMask.needsRebuild(previous: inputs, next: expanded))

        var resized = inputs
        resized.bounds.size.width = 202
        XCTAssertTrue(IslandChromeMask.needsRebuild(previous: inputs, next: resized))
    }

    func testCompactDynamicIslandMaskIsTopAlignedCapsule() {
        let screen = plainGeometry()
        let panelSize = NotchLayout.compactPanelSize(for: screen, chrome: .dynamicIsland)
        let bounds = CGRect(origin: .zero, size: panelSize)
        let rect = IslandChromeMask.maskRect(
            panelBounds: bounds,
            screen: screen,
            expanded: false,
            liveActivity: false,
            flipped: true
        )

        XCTAssertEqual(rect.width, NotchLayout.dynamicIslandIdleWidth)
        XCTAssertEqual(rect.height, NotchLayout.collapsedIdleHeight(for: screen, chrome: .dynamicIsland))
        XCTAssertEqual(rect.minY, bounds.minY, accuracy: 0.01)
        XCTAssertEqual(rect.midX, bounds.midX, accuracy: 0.01)
        XCTAssertEqual(rect.maxY, bounds.maxY - NotchLayout.dynamicIslandHoverSlop, accuracy: 0.01)
        XCTAssertEqual(IslandChromeMask.cornerRadius(expanded: false), NotchLayout.dynamicIslandHeight / 2)
        XCTAssertTrue(IslandChromeMask.usesAppKitMask(for: .dynamicIsland))
        XCTAssertFalse(IslandChromeMask.usesAppKitMask(for: .notch))
    }

    func testCompactMaskCornersStayOutsideTheCapsule() {
        let screen = plainGeometry()
        let panelSize = NotchLayout.compactPanelSize(for: screen, chrome: .dynamicIsland)
        let bounds = CGRect(origin: .zero, size: panelSize)
        let path = IslandChromeMask.path(
            panelBounds: bounds,
            screen: screen,
            expanded: false,
            liveActivity: false,
            flipped: true
        )
        let rect = IslandChromeMask.maskRect(
            panelBounds: bounds,
            screen: screen,
            expanded: false,
            liveActivity: false,
            flipped: true
        )

        XCTAssertTrue(path.contains(CGPoint(x: rect.midX, y: rect.midY)))
        XCTAssertFalse(path.contains(CGPoint(x: rect.minX + 0.5, y: rect.minY + 0.5)))
        XCTAssertFalse(path.contains(CGPoint(x: rect.maxX - 0.5, y: rect.minY + 0.5)))
        XCTAssertFalse(path.contains(CGPoint(x: rect.minX + 0.5, y: rect.maxY - 0.5)))
        XCTAssertFalse(path.contains(CGPoint(x: rect.maxX - 0.5, y: rect.maxY - 0.5)))
        XCTAssertFalse(path.contains(CGPoint(x: 0.5, y: 0.5)))
        XCTAssertFalse(path.contains(CGPoint(x: bounds.maxX - 0.5, y: bounds.maxY - 0.5)))
    }

    func testExpandedDynamicIslandMaskUsesHubCornerRadius() {
        let screen = plainGeometry()
        let size = NotchLayout.expandedPanelSize(for: screen, chrome: .dynamicIsland)
        let bounds = CGRect(origin: .zero, size: size)
        let rect = IslandChromeMask.maskRect(
            panelBounds: bounds,
            screen: screen,
            expanded: true,
            liveActivity: false,
            flipped: true
        )
        let path = IslandChromeMask.path(
            panelBounds: bounds,
            screen: screen,
            expanded: true,
            liveActivity: false,
            flipped: true
        )

        XCTAssertEqual(rect, bounds)
        XCTAssertEqual(IslandChromeMask.cornerRadius(expanded: true), MorganizerTheme.Radius.expandedBottom)
        XCTAssertTrue(path.contains(CGPoint(x: bounds.midX, y: bounds.midY)))
        XCTAssertFalse(path.contains(CGPoint(x: 0.5, y: 0.5)))
        XCTAssertFalse(path.contains(CGPoint(x: bounds.maxX - 0.5, y: bounds.maxY - 0.5)))
    }

    func testLiveActivityWidensCompactMaskWithoutChangingHeight() {
        let screen = plainGeometry()
        let idlePanel = NotchLayout.compactPanelSize(
            for: screen,
            liveActivity: false,
            chrome: .dynamicIsland
        )
        let livePanel = NotchLayout.compactPanelSize(
            for: screen,
            liveActivity: true,
            chrome: .dynamicIsland
        )
        let idle = IslandChromeMask.maskRect(
            panelBounds: CGRect(origin: .zero, size: idlePanel),
            screen: screen,
            expanded: false,
            liveActivity: false,
            flipped: true
        )
        let live = IslandChromeMask.maskRect(
            panelBounds: CGRect(origin: .zero, size: livePanel),
            screen: screen,
            expanded: false,
            liveActivity: true,
            flipped: true
        )

        XCTAssertEqual(idle.width, NotchLayout.dynamicIslandIdleWidth)
        XCTAssertEqual(live.width, NotchLayout.dynamicIslandLiveWidth)
        XCTAssertEqual(idle.height, live.height)
        XCTAssertGreaterThan(live.width, idle.width)
    }

    func testIslandPanelStaysTransparentAndSkipsNoOpFrameUpdates() {
        let screen = plainGeometry()
        let size = NotchLayout.compactPanelSize(for: screen, chrome: .dynamicIsland)
        let frame = NotchLayout.frame(for: size, expanded: false, screen: screen, chrome: .dynamicIsland)
        let panel = IslandPanel(contentRect: frame)
        let host = IslandHostingView(rootView: Color.clear)
        panel.contentView = host
        panel.applyChromeMask(
            chrome: .dynamicIsland,
            expanded: false,
            liveActivity: false,
            screen: screen
        )

        XCTAssertFalse(panel.isOpaque)
        XCTAssertEqual(panel.backgroundColor, .clear)
        XCTAssertFalse(panel.hasShadow)
        XCTAssertTrue(host.wantsLayer)
        XCTAssertEqual(host.layer?.isOpaque, false)
        XCTAssertNotNil(host.layer?.mask)

        XCTAssertTrue(panel.setIslandFrame(frame.offsetBy(dx: 12, dy: 0)))
        XCTAssertFalse(panel.setIslandFrame(panel.frame))
        XCTAssertFalse(panel.isOpaque)
        XCTAssertEqual(panel.backgroundColor, .clear)
        XCTAssertNotNil(panel.contentView?.layer?.mask)

        let rebuildsAfterApply = panel.chromeMaskRebuildCount
        XCTAssertGreaterThan(rebuildsAfterApply, 0)
        panel.refreshChromeMask()
        panel.applyChromeMask(
            chrome: .dynamicIsland,
            expanded: false,
            liveActivity: false,
            screen: screen
        )
        XCTAssertEqual(panel.chromeMaskRebuildCount, rebuildsAfterApply)
        XCTAssertNotNil(panel.contentView?.layer?.mask)

        panel.applyChromeMask(
            chrome: .dynamicIsland,
            expanded: true,
            liveActivity: false,
            screen: screen
        )
        XCTAssertGreaterThan(panel.chromeMaskRebuildCount, rebuildsAfterApply)
        XCTAssertNotNil(panel.contentView?.layer?.mask)
        XCTAssertTrue(host.isFlipped)
        let maskRect = IslandChromeMask.maskRect(
            panelBounds: host.bounds,
            screen: screen,
            expanded: false,
            liveActivity: false,
            flipped: host.isFlipped
        )
        XCTAssertEqual(maskRect.minY, host.bounds.minY, accuracy: 0.01)
        XCTAssertEqual(
            maskRect.height,
            NotchLayout.collapsedIdleHeight(for: screen, chrome: .dynamicIsland),
            accuracy: 0.01
        )
    }

    func testNotchChromeClearsTheAppKitMask() {
        let screen = plainGeometry()
        let size = NotchLayout.compactPanelSize(for: screen, chrome: .notch)
        let frame = NotchLayout.frame(for: size, expanded: false, screen: screen, chrome: .notch)
        let panel = IslandPanel(contentRect: frame)
        panel.contentView = IslandHostingView(rootView: Color.clear)
        panel.applyChromeMask(
            chrome: .dynamicIsland,
            expanded: false,
            liveActivity: false,
            screen: screen
        )
        XCTAssertNotNil(panel.contentView?.layer?.mask)

        panel.applyChromeMask(
            chrome: .notch,
            expanded: false,
            liveActivity: false,
            screen: screen
        )
        XCTAssertNil(panel.contentView?.layer?.mask)
    }

    private func plainGeometry() -> NotchLayout.ScreenGeometry {
        NotchLayout.ScreenGeometry(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
    }
}
