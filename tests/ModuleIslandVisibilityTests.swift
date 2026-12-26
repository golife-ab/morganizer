import XCTest
@testable import MorganizerLib

final class ModuleIslandVisibilityTests: XCTestCase {
    func testBackgroundModulesSupportIndependentIslandVisibility() {
        XCTAssertTrue(MediaModule().runsOutsideExpandedIsland)
        XCTAssertTrue(ClipboardModule().runsOutsideExpandedIsland)
        XCTAssertTrue(FocusModule().runsOutsideExpandedIsland)
        XCTAssertTrue(HUDModule().runsOutsideExpandedIsland)
        XCTAssertTrue(ShelfModule().runsOutsideExpandedIsland)
        XCTAssertTrue(WindowUndoModule().runsOutsideExpandedIsland)
        XCTAssertTrue(WindowControlModule().runsOutsideExpandedIsland)
        XCTAssertTrue(SystemModule().runsOutsideExpandedIsland)
        XCTAssertTrue(ScrollModule().runsOutsideExpandedIsland)
    }

    func testNotesIsIslandOnly() {
        XCTAssertFalse(NotesModule().runsOutsideExpandedIsland)
        XCTAssertFalse(NotesModule().showsCompactLiveActivity)
    }
}
