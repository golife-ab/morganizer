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
    }

    func testTimingConstants() {
        XCTAssertEqual(MorganizerTheme.hoverEnterDelay, 0.12, accuracy: 0.001)
        XCTAssertEqual(MorganizerTheme.hoverExitGrace, 0.28, accuracy: 0.001)
        XCTAssertEqual(MorganizerTheme.panelCollapseDelay, 0.32, accuracy: 0.001)
    }
}