import Combine
import SwiftUI
import XCTest
@testable import MorganizerLib

final class ArtworkLoaderTests: XCTestCase {
    private func cover() throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 400, pixelsHigh: 400,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        let context = try XCTUnwrap(NSGraphicsContext(bitmapImageRep: bitmap)?.cgContext)
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 400))
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }

    func testCacheReusesDecodedCoverAcrossTracks() async throws {
        let bytes = try cover()
        let loader = ArtworkLoader { _ in bytes }
        var track = NowPlayingSnapshot(
            title: "First", artist: "Artist", album: "Album", isPlaying: true, client: .streaming,
            artworkURL: URL(string: "https://example.com/image")
        )
        let first = await loader.image(for: track)
        XCTAssertEqual(first?.width, 288)
        track.title = "Second"
        let second = await loader.image(for: track)
        XCTAssertTrue(first === second)
        track.artworkURL = URL(string: "https://example.com/other")
        let other = await loader.image(for: track)
        XCTAssertFalse(first === other)
    }

    func testFallbackOnIdleInvalidDataAndNetworkFailure() async {
        let loader = ArtworkLoader { _ in throw URLError(.notConnectedToInternet) }
        var track = NowPlayingSnapshot(
            title: "Song", artist: "", album: "", isPlaying: true, client: .streaming,
            artworkURL: URL(string: "https://example.com/image")
        )
        let failed = await loader.image(for: track)
        XCTAssertNil(failed)
        track.artworkData = Data([0])
        let invalid = await loader.image(for: track)
        XCTAssertNil(invalid)
        let idle = await loader.image(for: .idle)
        XCTAssertNil(idle)
    }

    @MainActor
    func testBothLayoutsRenderCoverAndClearOnIdle() async throws {
        let module = MediaModule()
        let loaded = expectation(description: "Artwork published")
        let subscription = module.$artwork.compactMap { $0 }.first().sink { _ in loaded.fulfill() }
        defer { subscription.cancel() }
        module.updatePlayback(NowPlayingSnapshot(
            title: "Song", artist: "Artist", album: "Album", isPlaying: true, client: .music,
            artworkData: try cover()
        ))
        await fulfillment(of: [loaded], timeout: 2)
        let compact = MediaCompactView(module: module).frame(width: 48, height: 28)
        let expanded = MediaExpandedView(module: module).frame(width: 560, height: 180)
        try assertCover(compact, side: 16)
        try assertCover(expanded, side: 144)
        module.updatePlayback(.idle)
        XCTAssertNil(module.artwork)
    }

    @MainActor
    private func assertCover(_ view: some View, side: Int) throws {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
        let redPixels = (0..<bitmap.pixelsWide).filter { x in
            guard let color = bitmap.colorAt(x: x, y: bitmap.pixelsHigh / 2)?.usingColorSpace(.deviceRGB)
            else { return false }
            return color.redComponent > 0.8 && color.greenComponent < 0.3 &&
                color.blueComponent < 0.3 && color.alphaComponent > 0.9
        }
        XCTAssertEqual(redPixels.count, side * 2, accuracy: 2)
    }
}
