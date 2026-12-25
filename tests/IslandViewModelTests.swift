import XCTest
@testable import MorganizerLib

final class IslandViewModelTests: XCTestCase {
    func testToggleExpandedUpdatesPublishedState() {
        let model = IslandViewModel()
        XCTAssertFalse(model.expanded)
        XCTAssertFalse(model.pinnedOpen)

        model.toggleExpanded()
        XCTAssertTrue(model.expanded)
        XCTAssertTrue(model.pinnedOpen)

        model.toggleExpanded()
        XCTAssertFalse(model.expanded)
        XCTAssertFalse(model.pinnedOpen)
    }

    func testHoverDoesNotPin() {
        let model = IslandViewModel()
        model.hoverEntered()
        XCTAssertTrue(model.expanded)
        XCTAssertFalse(model.pinnedOpen)

        model.hoverExited()
        XCTAssertFalse(model.expanded)
    }

    func testHoverExitKeepsPinnedOpen() {
        let model = IslandViewModel()
        model.toggleExpanded()
        model.hoverExited()
        XCTAssertTrue(model.expanded)
        XCTAssertTrue(model.pinnedOpen)
    }
}