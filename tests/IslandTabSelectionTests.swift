import XCTest
@testable import MorganizerLib

final class IslandTabSelectionTests: XCTestCase {
    func testResolvedKeepsVisibleSelection() {
        XCTAssertEqual(
            IslandTabSelection.resolved(current: "notes", visibleIDs: ["media", "notes"]),
            "notes"
        )
    }

    func testResolvedFallsBackWhenSelectionIsHiddenOrMissing() {
        XCTAssertEqual(
            IslandTabSelection.resolved(current: "hud", visibleIDs: ["media", "notes"]),
            "media"
        )
        XCTAssertEqual(
            IslandTabSelection.resolved(current: nil, visibleIDs: ["clipboard"]),
            "clipboard"
        )
    }

    func testResolvedReturnsNilWhenIslandHasNoVisibleModules() {
        XCTAssertNil(IslandTabSelection.resolved(current: "media", visibleIDs: []))
        XCTAssertNil(IslandTabSelection.resolved(current: nil, visibleIDs: []))
    }

    func testAdjacentCyclesVisibleTabsAndWraps() {
        let visible = ["media", "notes", "shelf"]
        XCTAssertEqual(
            IslandTabSelection.adjacent(current: "media", visibleIDs: visible, offset: 1),
            "notes"
        )
        XCTAssertEqual(
            IslandTabSelection.adjacent(current: "shelf", visibleIDs: visible, offset: 1),
            "media"
        )
        XCTAssertEqual(
            IslandTabSelection.adjacent(current: "media", visibleIDs: visible, offset: -1),
            "shelf"
        )
    }

    func testAdjacentIgnoresHiddenSelectionAndEmptyIsland() {
        XCTAssertEqual(
            IslandTabSelection.adjacent(current: "hud", visibleIDs: ["media", "notes"], offset: 1),
            "notes"
        )
        XCTAssertNil(IslandTabSelection.adjacent(current: "media", visibleIDs: [], offset: 1))
        XCTAssertNil(IslandTabSelection.adjacent(current: nil, visibleIDs: [], offset: -1))
    }

    func testAdjacentOnSingleVisibleTabStaysPut() {
        XCTAssertEqual(
            IslandTabSelection.adjacent(current: "notes", visibleIDs: ["notes"], offset: 1),
            "notes"
        )
        XCTAssertEqual(
            IslandTabSelection.adjacent(current: "notes", visibleIDs: ["notes"], offset: -1),
            "notes"
        )
    }
}
