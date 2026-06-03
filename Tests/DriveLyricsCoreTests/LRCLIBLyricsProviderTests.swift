import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import DriveLyricsCore

final class LRCLIBLyricsProviderTests: XCTestCase {
    override func tearDown() {
        LRCLIBURLProtocolStub.requestHandler = nil
        super.tearDown()
    }

    func testFetchLyricsUsesPublicGetEndpointAndParsesSyncedLyrics() async throws {
        LRCLIBURLProtocolStub.requestHandler = { request in
            let components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)
            XCTAssertEqual(request.url?.path, "/api/get")
            XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "DriveLyricsTests/1.0")
            XCTAssertEqual(components?.queryValue("track_name"), "Test Drive")
            XCTAssertEqual(components?.queryValue("artist_name"), "Test Artist")
            XCTAssertEqual(components?.queryValue("album_name"), "Night Roads")
            XCTAssertEqual(components?.queryValue("duration"), "180")

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data("""
            {
              "instrumental": false,
              "syncedLyrics": "[00:01.00]First line\\n[00:02.50]Second line"
            }
            """.utf8)
            return (response, data)
        }

        let provider = LRCLIBLyricsProvider(
            session: URLSession.lrclibStubbed,
            baseURL: URL(string: "https://lrclib.example")!,
            userAgent: "DriveLyricsTests/1.0"
        )
        let track = TrackIdentity(
            id: "track",
            title: "Test Drive",
            artist: "Test Artist",
            album: "Night Roads",
            durationMS: 180_000
        )

        let lyrics = try await provider.fetchLyrics(for: track)

        XCTAssertEqual(lyrics, [
            LyricLine(startTime: 1.0, text: "First line"),
            LyricLine(startTime: 2.5, text: "Second line")
        ])
    }

    func testFetchLyricsThrowsUnavailableForInstrumentalTracks() async throws {
        LRCLIBURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(#"{ "instrumental": true, "syncedLyrics": null }"#.utf8))
        }

        let provider = LRCLIBLyricsProvider(
            session: URLSession.lrclibStubbed,
            baseURL: URL(string: "https://lrclib.example")!
        )
        let track = TrackIdentity(
            id: "track",
            title: "Instrumental",
            artist: "Test Artist",
            album: "Night Roads",
            durationMS: 180_000
        )

        do {
            _ = try await provider.fetchLyrics(for: track)
            XCTFail("Expected unavailable lyrics")
        } catch LyricsProviderError.unavailable {
            // Expected.
        } catch {
            XCTFail("Expected unavailable, got \(error)")
        }
    }
}

private final class LRCLIBURLProtocolStub: URLProtocol {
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
    static var lrclibStubbed: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [LRCLIBURLProtocolStub.self]
        return URLSession(configuration: configuration)
    }
}

private extension URLComponents {
    func queryValue(_ name: String) -> String? {
        queryItems?.first(where: { $0.name == name })?.value
    }
}
