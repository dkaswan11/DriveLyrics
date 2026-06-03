import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum SpotifyPlaybackError: Error {
    case notModified
    case unsupportedItem
    case requestFailed(Int)
}

public enum PlaybackPollEvent: Sendable {
    case playback(PlaybackState)
    case failure(String)
}

public final class SpotifyPlaybackService: @unchecked Sendable {
    private let accessTokenProvider: @Sendable () async throws -> String
    private let session: URLSession

    public init(
        accessTokenProvider: @escaping @Sendable () async throws -> String,
        session: URLSession = .shared
    ) {
        self.accessTokenProvider = accessTokenProvider
        self.session = session
    }

    public func currentPlayback() async throws -> PlaybackState {
        let token = try await accessTokenProvider()
        var request = URLRequest(url: URL(string: "https://api.spotify.com/v1/me/player/currently-playing?additional_types=track")!)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 204 {
                return PlaybackState(track: nil, progressMS: 0, isPlaying: false)
            }

            guard (200..<300).contains(http.statusCode) else {
                throw SpotifyPlaybackError.requestFailed(http.statusCode)
            }
        }

        let payload = try JSONDecoder().decode(CurrentlyPlayingResponse.self, from: data)
        guard let item = payload.item else {
            return PlaybackState(track: nil, progressMS: payload.progressMS ?? 0, isPlaying: payload.isPlaying)
        }

        let artist = item.artists.map(\.name).joined(separator: ", ")
        let artwork = item.album.images.sorted { $0.width > $1.width }.first?.url

        return PlaybackState(
            track: TrackIdentity(
                id: item.id,
                title: item.name,
                artist: artist,
                album: item.album.name,
                artworkURL: artwork,
                durationMS: item.durationMS,
                isrc: item.externalIDs?.isrc
            ),
            progressMS: payload.progressMS ?? 0,
            isPlaying: payload.isPlaying
        )
    }

    public func poll(every interval: Duration = .seconds(2)) -> AsyncStream<PlaybackPollEvent> {
        AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    do {
                        continuation.yield(.playback(try await currentPlayback()))
                    } catch {
                        continuation.yield(.failure(Self.pollFailureMessage(for: error)))
                    }
                    try? await Task.sleep(for: interval)
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private static func pollFailureMessage(for error: Error) -> String {
        if case SpotifyPlaybackError.requestFailed(let statusCode) = error {
            return "Spotify playback request failed with HTTP \(statusCode)."
        }

        return "Could not update Spotify playback."
    }
}

private struct CurrentlyPlayingResponse: Decodable {
    let isPlaying: Bool
    let progressMS: Int?
    let item: SpotifyTrack?

    enum CodingKeys: String, CodingKey {
        case isPlaying = "is_playing"
        case progressMS = "progress_ms"
        case currentlyPlayingType = "currently_playing_type"
        case item
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isPlaying = try container.decode(Bool.self, forKey: .isPlaying)
        progressMS = try container.decodeIfPresent(Int.self, forKey: .progressMS)

        let playbackType = try container.decodeIfPresent(String.self, forKey: .currentlyPlayingType)
        if playbackType == nil || playbackType == "track" {
            item = try container.decodeIfPresent(SpotifyTrack.self, forKey: .item)
        } else {
            item = nil
        }
    }
}

private struct SpotifyTrack: Decodable {
    let id: String
    let name: String
    let durationMS: Int
    let artists: [SpotifyArtist]
    let album: SpotifyAlbum
    let externalIDs: ExternalIDs?

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case durationMS = "duration_ms"
        case artists
        case album
        case externalIDs = "external_ids"
    }
}

private struct SpotifyArtist: Decodable {
    let name: String
}

private struct SpotifyAlbum: Decodable {
    let name: String
    let images: [SpotifyImage]
}

private struct SpotifyImage: Decodable {
    let url: URL
    let width: Int
}

private struct ExternalIDs: Decodable {
    let isrc: String?
}
