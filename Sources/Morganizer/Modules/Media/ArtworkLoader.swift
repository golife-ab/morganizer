import Foundation
import ImageIO

actor ArtworkLoader {
    private let cache = NSCache<NSURL, CGImage>()
    private let fetch: @Sendable (URL) async throws -> Data

    init(fetch: @escaping @Sendable (URL) async throws -> Data = { url in
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }) {
        self.fetch = fetch
        cache.countLimit = 32
    }

    func image(for snapshot: NowPlayingSnapshot) async -> CGImage? {
        guard !snapshot.isIdle, !Task.isCancelled else { return nil }
        if let data = snapshot.artworkData { return decode(data) }
        guard let url = snapshot.artworkURL, url.scheme?.lowercased() == "https" else { return nil }
        if let image = cache.object(forKey: url as NSURL) { return image }
        guard let data = try? await fetch(url), !Task.isCancelled,
              let image = decode(data) else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }

    private func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        // Decode the 144-point cover at Retina resolution before handing it to SwiftUI.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 288,
            kCGImageSourceShouldCacheImmediately: true
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
