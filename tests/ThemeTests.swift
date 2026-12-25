import SwiftUI
import XCTest
@testable import MorganizerLib

final class ThemeTests: XCTestCase {
    func testCompactSmallerThanExpandedHub() {
        XCTAssertLessThan(
            MorganizerTheme.Size.compactPillHeight,
            MorganizerTheme.Size.expandedHubHeight
        )
        XCTAssertLessThan(
            MorganizerTheme.Size.compactPillMinWidth,
            MorganizerTheme.Size.expandedHubWidth
        )
    }

    func testSpacingIncreases() {
        XCTAssertLessThan(MorganizerTheme.Spacing.xs, MorganizerTheme.Spacing.md)
        XCTAssertLessThan(MorganizerTheme.Spacing.md, MorganizerTheme.Spacing.xl)
    }

    func testIslandCornerRadii() {
        XCTAssertLessThan(MorganizerTheme.Radius.compactBottom, MorganizerTheme.Radius.expandedBottom)
        XCTAssertEqual(MorganizerTheme.Radius.innerSurface, 16)
        XCTAssertLessThan(MorganizerTheme.Radius.compactTop, MorganizerTheme.Radius.expandedTop)
    }

    func testTimingConstants() {
        XCTAssertEqual(MorganizerTheme.hoverEnterDelay, 0.16, accuracy: 0.001)
        XCTAssertEqual(MorganizerTheme.hoverExitGrace, 0.15, accuracy: 0.001)
        XCTAssertEqual(MorganizerTheme.panelCollapseDelay, 0.42, accuracy: 0.001)
    }

    func testSpringTokensMatchOpenAndCloseFeel() {
        XCTAssertEqual(MorganizerTheme.openSpring, .spring(response: 0.39, dampingFraction: 0.92))
        XCTAssertEqual(MorganizerTheme.closeSpring, .spring(response: 0.24, dampingFraction: 0.94))
    }

    func testExpandedHubMatchesPhysicalNotch() {
        XCTAssertEqual(MorganizerTheme.ColorToken.hubBackground, Color.black)
        XCTAssertEqual(MorganizerTheme.ColorToken.hubRim, Color.white.opacity(0.12))
        XCTAssertEqual(MorganizerTheme.Size.expandedHubWidth, 636)
        XCTAssertEqual(MorganizerTheme.Size.expandedHubHeight, 236)
    }

    func testCompactPillDimensions() {
        XCTAssertGreaterThan(MorganizerTheme.Size.compactPillMinWidth, 160)
        XCTAssertLessThanOrEqual(MorganizerTheme.Size.compactPillMinWidth, 220)
        XCTAssertEqual(MorganizerTheme.Size.compactPillHeight, 32)
    }
}
