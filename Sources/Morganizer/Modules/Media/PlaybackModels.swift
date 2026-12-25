import Foundation

public enum PlaybackClient: String, CaseIterable, Equatable, Sendable {
    case music
    case streaming

    public var bundleIdentifier: String {
        switch self {
        case .music: return "com.apple.Music"
        case .streaming: return SystemPlaybackAppRunning.streamingIdentifier ?? ""
        }
    }
}

public struct NowPlayingSnapshot: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String
    public var isPlaying: Bool
    public var client: PlaybackClient
    public var artworkURL: URL?
    public var artworkData: Data?

    public init(
        title: String, artist: String, album: String, isPlaying: Bool, client: PlaybackClient,
        artworkURL: URL? = nil, artworkData: Data? = nil
    ) {
        self.title = title
        self.artist = artist
        self.album = album
        self.isPlaying = isPlaying
        self.client = client
        self.artworkURL = artworkURL
        self.artworkData = artworkData
    }

    public static let idle = NowPlayingSnapshot(
        title: "Nothing playing",
        artist: "",
        album: "",
        isPlaying: false,
        client: .music
    )

    public var isIdle: Bool {
        title == Self.idle.title && artist.isEmpty && !isPlaying
    }
}

public struct AudioOutputDevice: Identifiable, Equatable, Sendable {
    public let id: UInt32
    public let name: String
    public let isDefault: Bool

    public init(id: UInt32, name: String, isDefault: Bool) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
    }
}