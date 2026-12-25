import XCTest
@testable import MorganizerLib

final class ThemeTests: XCTestCase {
    func testPillSmallerThanHub() {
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
}