import Foundation

public struct TrackIdentity: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let album: String?
    public let artworkURL: URL?
    public let durationMS: Int
    public let isrc: String?

    public init(
        id: String,
        title: String,
        artist: String,
        album: String? = nil,
        artworkURL: URL? = nil,
        durationMS: Int,
        isrc: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.artworkURL = artworkURL
        self.durationMS = durationMS
        self.isrc = isrc
    }
}

public struct LyricLine: Codable, Equatable, Sendable, Identifiable {
    public var id: TimeInterval { startTime }
    public let startTime: TimeInterval
    public let text: String

    public init(startTime: TimeInterval, text: String) {
        self.startTime = startTime
        self.text = text
    }
}

public struct PlaybackState: Codable, Equatable, Sendable {
    public let track: TrackIdentity?
    public let progressMS: Int
    public let isPlaying: Bool
    public let fetchedAt: Date

    public init(track: TrackIdentity?, progressMS: Int, isPlaying: Bool, fetchedAt: Date = Date()) {
        self.track = track
        self.progressMS = progressMS
        self.isPlaying = isPlaying
        self.fetchedAt = fetchedAt
    }
}

public enum PlaybackTransition: String, Codable, Equatable, Sendable {
    case none
    case started
    case stopped
    case trackChanged
    case paused
    case resumed
    case seeked
}

public struct SyncedLyricsState: Codable, Equatable, Sendable {
    public let track: TrackIdentity?
    public let previousLine: LyricLine?
    public let currentLine: LyricLine?
    public let nextLine: LyricLine?
    public let currentLineProgress: Double
    public let estimatedPlaybackTime: TimeInterval
    public let isPlaying: Bool
    public let hasLyrics: Bool

    private enum CodingKeys: String, CodingKey {
        case track
        case previousLine
        case currentLine
        case nextLine
        case currentLineProgress
        case estimatedPlaybackTime
        case isPlaying
        case hasLyrics
    }

    public init(
        track: TrackIdentity?,
        previousLine: LyricLine?,
        currentLine: LyricLine?,
        nextLine: LyricLine?,
        currentLineProgress: Double,
        estimatedPlaybackTime: TimeInterval,
        isPlaying: Bool,
        hasLyrics: Bool
    ) {
        self.track = track
        self.previousLine = previousLine
        self.currentLine = currentLine
        self.nextLine = nextLine
        self.currentLineProgress = min(1, max(0, currentLineProgress))
        self.estimatedPlaybackTime = estimatedPlaybackTime
        self.isPlaying = isPlaying
        self.hasLyrics = hasLyrics
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            track: try container.decodeIfPresent(TrackIdentity.self, forKey: .track),
            previousLine: try container.decodeIfPresent(LyricLine.self, forKey: .previousLine),
            currentLine: try container.decodeIfPresent(LyricLine.self, forKey: .currentLine),
            nextLine: try container.decodeIfPresent(LyricLine.self, forKey: .nextLine),
            currentLineProgress: try container.decode(Double.self, forKey: .currentLineProgress),
            estimatedPlaybackTime: try container.decode(TimeInterval.self, forKey: .estimatedPlaybackTime),
            isPlaying: try container.decode(Bool.self, forKey: .isPlaying),
            hasLyrics: try container.decode(Bool.self, forKey: .hasLyrics)
        )
    }

    public static let empty = SyncedLyricsState(
        track: nil,
        previousLine: nil,
        currentLine: nil,
        nextLine: nil,
        currentLineProgress: 0,
        estimatedPlaybackTime: 0,
        isPlaying: false,
        hasLyrics: false
    )
}

public struct SharedNowPlayingSnapshot: Codable, Equatable, Sendable {
    public let title: String
    public let artist: String
    public let currentLyric: String
    public let nextLyric: String
    public let isPlaying: Bool
    public let updatedAt: Date
    public let artworkURL: URL?
    public let currentLineProgress: Double

    private enum CodingKeys: String, CodingKey {
        case title
        case artist
        case currentLyric
        case nextLyric
        case isPlaying
        case updatedAt
        case artworkURL
        case currentLineProgress
    }

    public init(
        title: String,
        artist: String,
        currentLyric: String,
        nextLyric: String,
        isPlaying: Bool,
        updatedAt: Date = Date(),
        artworkURL: URL?,
        currentLineProgress: Double
    ) {
        self.title = title
        self.artist = artist
        self.currentLyric = currentLyric
        self.nextLyric = nextLyric
        self.isPlaying = isPlaying
        self.updatedAt = updatedAt
        self.artworkURL = artworkURL
        self.currentLineProgress = min(1, max(0, currentLineProgress))
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            title: try container.decode(String.self, forKey: .title),
            artist: try container.decode(String.self, forKey: .artist),
            currentLyric: try container.decode(String.self, forKey: .currentLyric),
            nextLyric: try container.decode(String.self, forKey: .nextLyric),
            isPlaying: try container.decode(Bool.self, forKey: .isPlaying),
            updatedAt: try container.decode(Date.self, forKey: .updatedAt),
            artworkURL: try container.decodeIfPresent(URL.self, forKey: .artworkURL),
            currentLineProgress: try container.decode(Double.self, forKey: .currentLineProgress)
        )
    }

    public static let placeholder = SharedNowPlayingSnapshot(
        title: "DriveLyrics",
        artist: "No active song",
        currentLyric: "Play a Spotify track to begin",
        nextLyric: "",
        isPlaying: false,
        artworkURL: nil,
        currentLineProgress: 0
    )
}
