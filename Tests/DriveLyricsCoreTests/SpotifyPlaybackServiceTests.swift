import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import DriveLyricsCore

final class SpotifyPlaybackServiceTests: XCTestCase {
    override func tearDown() {
        SpotifyPlaybackURLProtocolStub.requestHandler = nil
        super.tearDown()
    }

    func testCurrentPlaybackParsesSpotifyTrackMetadata() async throws {
        SpotifyPlaybackURLProtocolStub.requestHandler = { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            XCTAssertEqual(request.url?.path, "/v1/me/player/currently-playing")
            XCTAssertEqual(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryValue("additional_types"), "track")

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            let data = Data("""
            {
              "is_playing": true,
              "progress_ms": 42000,
              "item": {
                "id": "spotify-track-id",
                "name": "Test Drive",
                "duration_ms": 180000,
                "external_ids": { "isrc": "USRC17607839" },
                "artists": [
                  { "name": "Artist One" },
                  { "name": "Artist Two" }
                ],
                "album": {
                  "name": "Night Roads",
                  "images": [
                    { "url": "https://example.com/small.jpg", "width": 64 },
                    { "url": "https://example.com/large.jpg", "width": 640 }
                  ]
                }
              }
            }
            """.utf8)

            return (response, data)
        }

        let service = SpotifyPlaybackService(
            accessTokenProvider: { "test-token" },
            session: URLSession.spotifyPlaybackStubbed
        )

        let playback = try await service.currentPlayback()

        XCTAssertTrue(playback.isPlaying)
        XCTAssertEqual(playback.progressMS, 42_000)
        XCTAssertEqual(playback.track?.id, "spotify-track-id")
        XCTAssertEqual(playback.track?.title, "Test Drive")
        XCTAssertEqual(playback.track?.artist, "Artist One, Artist Two")
        XCTAssertEqual(playback.track?.album, "Night Roads")
        XCTAssertEqual(playback.track?.artworkURL?.absoluteString, "https://example.com/large.jpg")
        XCTAssertEqual(playback.track?.durationMS, 180_000)
        XCTAssertEqual(playback.track?.isrc, "USRC17607839")
    }

    func testNonTrackPlaybackReturnsEmptyPlaybackState() async throws {
        SpotifyPlaybackURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!

            let data = Data("""
            {
              "is_playing": true,
              "progress_ms": 12000,
              "currently_playing_type": "episode",
              "item": {
                "id": "episode-id",
                "name": "A spoken-word interlude"
              }
            }
            """.utf8)

            return (response, data)
        }

        let service = SpotifyPlaybackService(
            accessTokenProvider: { "test-token" },
            session: URLSession.spotifyPlaybackStubbed
        )

        let playback = try await service.currentPlayback()

        XCTAssertNil(playback.track)
        XCTAssertTrue(playback.isPlaying)
        XCTAssertEqual(playback.progressMS, 12_000)
    }

    func testNoCurrentlyPlayingReturnsEmptyPlaybackState() async throws {
        SpotifyPlaybackURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 204,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data())
        }

        let service = SpotifyPlaybackService(
            accessTokenProvider: { "test-token" },
            session: URLSession.spotifyPlaybackStubbed
        )

        let playback = try await service.currentPlayback()

        XCTAssertNil(playback.track)
        XCTAssertFalse(playback.isPlaying)
        XCTAssertEqual(playback.progressMS, 0)
    }

    func testPollYieldsFailureForSpotifyHTTPError() async throws {
        SpotifyPlaybackURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 503,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data())
        }

        let service = SpotifyPlaybackService(
            accessTokenProvider: { "test-token" },
            session: URLSession.spotifyPlaybackStubbed
        )

        var iterator = service.poll(every: .seconds(60)).makeAsyncIterator()
        let event = await iterator.next()

        switch event {
        case .some(.failure(let message)):
            XCTAssertEqual(message, "Spotify playback request failed with HTTP 503.")
        default:
            XCTFail("Expected failure event")
        }
    }
}

private final class SpotifyPlaybackURLProtocolStub: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let requestHandler = Self.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try requestHandler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

private extension URLSession {
    static var spotifyPlaybackStubbed: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SpotifyPlaybackURLProtocolStub.self]
        return URLSession(configuration: configuration)
    }
}

private extension URLComponents {
    func queryValue(_ name: String) -> String? {
        queryItems?.first(where: { $0.name == name })?.value
    }
}
