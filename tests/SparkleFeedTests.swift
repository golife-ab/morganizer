import XCTest

final class SparkleFeedTests: XCTestCase {
    func testInfoPlistContainsSparkleFeedAndPublicKey() throws {
        let plistURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("assets/Info.plist")
        let data = try Data(contentsOf: plistURL)
        let plist = try XCTUnwrap(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )

        let feed = try XCTUnwrap(plist["SUFeedURL"] as? String)
        XCTAssertEqual(
            feed,
            "https://github.com/golife-ab/morganizer/releases/latest/download/appcast.xml"
        )
        XCTAssertTrue(feed.hasPrefix("https://"))

        let publicKey = try XCTUnwrap(plist["SUPublicEDKey"] as? String)
        XCTAssertFalse(publicKey.isEmpty)
        XCTAssertNotEqual(publicKey, "REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY")
        XCTAssertGreaterThanOrEqual(publicKey.count, 40)
    }
}
