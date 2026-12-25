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

    func testCompactTapPinsOpen() {
        let model = IslandViewModel()
        model.compactTapped()
        XCTAssertTrue(model.expanded)
        XCTAssertTrue(model.pinnedOpen)
    }

    func testHoverEnterDebounced() {
        let model = IslandViewModel()
        model.hoverEntered()
        XCTAssertFalse(model.expanded)

        let enter = expectation(description: "hover enter")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            XCTAssertTrue(model.expanded)
            XCTAssertFalse(model.pinnedOpen)
            enter.fulfill()
        }
        wait(for: [enter], timeout: 1)
    }

    func testHoverExitGraceCollapsesWhenUnpinned() {
        let model = IslandViewModel()
        model.hoverEntered()
        let enter = expectation(description: "expanded")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            enter.fulfill()
        }
        wait(for: [enter], timeout: 1)

        model.hoverExited()
        XCTAssertTrue(model.expanded)
        let exit = expectation(description: "collapsed")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
            XCTAssertFalse(model.expanded)
            exit.fulfill()
        }
        wait(for: [exit], timeout: 1)
    }

    func testHoverExitKeepsPinnedOpen() {
        let model = IslandViewModel()
        model.compactTapped()
        model.hoverExited()
        XCTAssertTrue(model.expanded)
        XCTAssertTrue(model.pinnedOpen)
    }

    func testPointerDownOutsideCollapses() {
        let model = IslandViewModel()
        model.compactTapped()
        model.pointerDownOutside()
        XCTAssertFalse(model.expanded)
        XCTAssertFalse(model.pinnedOpen)
    }
}