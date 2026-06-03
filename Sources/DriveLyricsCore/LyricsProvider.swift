import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public protocol LyricsProvider: Sendable {
    func fetchLyrics(for track: TrackIdentity) async throws -> [LyricLine]
}

public enum LyricsProviderError: Error, Equatable {
    case unavailable
    case malformedResponse
}

public struct MockLyricsProvider: LyricsProvider {
    public init() {}

    public func fetchLyrics(for track: TrackIdentity) async throws -> [LyricLine] {
        [
            LyricLine(startTime: 0.0, text: "Road lights fade into the glass"),
            LyricLine(startTime: 4.5, text: "Every beat keeps time with the lane"),
            LyricLine(startTime: 9.0, text: "Hands steady, eyes ahead"),
            LyricLine(startTime: 13.5, text: "The chorus glows without a name"),
            LyricLine(startTime: 18.0, text: "Tonight we follow the sound"),
            LyricLine(startTime: 24.0, text: "Line by line, the miles unwind")
        ]
    }
}

public struct LRCLIBLyricsProvider: LyricsProvider {
    private let session: URLSession
    private let baseURL: URL
    private let userAgent: String

    public init(
        session: URLSession = .shared,
        baseURL: URL = URL(string: "https://lrclib.net")!,
        userAgent: String = "DriveLyrics/0.1"
    ) {
        self.session = session
        self.baseURL = baseURL
        self.userAgent = userAgent
    }

    public func fetchLyrics(for track: TrackIdentity) async throws -> [LyricLine] {
        guard let album = track.album, !album.isEmpty else {
            throw LyricsProviderError.unavailable
        }

        var components = URLComponents(url: baseURL.appendingPathComponent("api/get"), resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist),
            URLQueryItem(name: "album_name", value: album),
            URLQueryItem(name: "duration", value: String(Int((Double(track.durationMS) / 1000).rounded())))
        ]

        guard let url = components?.url else { throw LyricsProviderError.unavailable }

        var request = URLRequest(url: url)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 404 {
                throw LyricsProviderError.unavailable
            }

            guard (200..<300).contains(http.statusCode) else {
                throw LyricsProviderError.unavailable
            }
        }

        let payload = try JSONDecoder().decode(LRCLIBLyricsResponse.self, from: data)

        guard payload.instrumental == false,
              let syncedLyrics = payload.syncedLyrics,
              !syncedLyrics.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { throw LyricsProviderError.unavailable }

        let parsed = LRCTimestampParser.parse(syncedLyrics)
        guard !parsed.isEmpty else { throw LyricsProviderError.malformedResponse }
        return parsed
    }

    private struct LRCLIBLyricsResponse: Decodable {
        let instrumental: Bool
        let syncedLyrics: String?
    }
}

public enum LRCTimestampParser {
    public static func parse(_ text: String) -> [LyricLine] {
        text
            .split(whereSeparator: \.isNewline)
            .flatMap { parseLine(String($0)) }
            .sorted { $0.startTime < $1.startTime }
    }

    private static func parseLine(_ line: String) -> [LyricLine] {
        if line.hasPrefix("[ar:") || line.hasPrefix("[ti:") || line.hasPrefix("[al:") || line.hasPrefix("[by:") || line.hasPrefix("[offset:") {
            return []
        }

        var remainder = line[...]
        var timestamps: [TimeInterval] = []

        while remainder.first == "[",
              let close = remainder.firstIndex(of: "]") {
            let timestamp = String(remainder[remainder.index(after: remainder.startIndex)..<close])
            guard let seconds = parseTimestamp(timestamp) else { return [] }
            timestamps.append(seconds)
            remainder = remainder[remainder.index(after: close)...]
        }

        let lyricText = String(remainder).trimmingCharacters(in: .whitespaces)
        guard !timestamps.isEmpty, !lyricText.isEmpty else { return [] }
        return timestamps.map { LyricLine(startTime: $0, text: lyricText) }
    }

    private static func parseTimestamp(_ timestamp: String) -> TimeInterval? {
        let parts = timestamp.split(separator: ":")
        guard parts.count == 2,
              let minutes = Double(parts[0]),
              let seconds = Double(parts[1]),
              seconds >= 0,
              seconds < 60
        else { return nil }

        return minutes * 60 + seconds
    }
}
