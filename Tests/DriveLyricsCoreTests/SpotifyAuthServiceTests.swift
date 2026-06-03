import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import DriveLyricsCore

final class SpotifyAuthServiceTests: XCTestCase {
    override func tearDown() {
        SpotifyAuthURLProtocolStub.requestHandler = nil
        super.tearDown()
    }

    func testAuthorizationURLContainsRequiredScopesAndPKCEFields() throws {
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            )
        )

        let url = try service.authorizationURL()
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value: (String) -> String? = { name in
            items.first(where: { $0.name == name })?.value
        }

        XCTAssertEqual(value("response_type"), "code")
        XCTAssertEqual(value("client_id"), "client-id")
        XCTAssertEqual(value("redirect_uri"), "drivelyrics://spotify-auth")
        XCTAssertEqual(value("code_challenge_method"), "S256")
        XCTAssertNotNil(value("code_challenge"))
        XCTAssertNotNil(value("state"))
        XCTAssertEqual(value("scope"), "user-read-currently-playing user-read-playback-state")
    }

    func testCallbackRejectsMismatchedStateBeforeTokenExchange() async throws {
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            )
        )
        _ = try service.authorizationURL()

        do {
            try await service.handleCallback(URL(string: "drivelyrics://spotify-auth?code=abc&state=wrong")!)
            XCTFail("Expected state mismatch")
        } catch SpotifyAuthError.stateMismatch {
            // Expected.
        } catch {
            XCTFail("Expected state mismatch, got \(error)")
        }
    }

    func testCallbackRejectsUnexpectedRedirectURI() async throws {
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            )
        )
        let authorizationURL = try service.authorizationURL()
        let state = URLComponents(url: authorizationURL, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "state" })?
            .value

        do {
            try await service.handleCallback(URL(string: "otherapp://spotify-auth?code=abc&state=\(state ?? "")")!)
            XCTFail("Expected invalid callback")
        } catch SpotifyAuthError.invalidCallback {
            // Expected.
        } catch {
            XCTFail("Expected invalid callback, got \(error)")
        }
    }

    func testCallbackExchangesCodeAndSavesToken() async throws {
        SpotifyAuthURLProtocolStub.requestHandler = { request in
            XCTAssertEqual(request.url?.absoluteString, "https://accounts.spotify.com/api/token")
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded")

            let body = request.formBodyString()
            XCTAssertTrue(body.contains("grant_type=authorization_code"))
            XCTAssertTrue(body.contains("code=callback-code"))
            XCTAssertTrue(body.contains("redirect_uri=drivelyrics%3A%2F%2Fspotify-auth"))
            XCTAssertTrue(body.contains("client_id=client-id"))
            XCTAssertTrue(body.contains("code_verifier="))

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data("""
            {
              "access_token": "initial-access-token",
              "refresh_token": "initial-refresh-token",
              "expires_in": 3600
            }
            """.utf8)
            return (response, data)
        }

        let tokenStore = MemoryTokenStore(token: nil)
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )
        let authorizationURL = try service.authorizationURL()
        let state = URLComponents(url: authorizationURL, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "state" })?
            .value

        try await service.handleCallback(URL(string: "drivelyrics://spotify-auth?code=callback-code&state=\(state ?? "")")!)

        XCTAssertEqual(tokenStore.savedTokens.last?.accessToken, "initial-access-token")
        XCTAssertEqual(tokenStore.savedTokens.last?.refreshToken, "initial-refresh-token")
        XCTAssertEqual(tokenStore.savedTokens.count, 1)
    }

    func testCallbackTokenEndpointFailureDoesNotSaveToken() async throws {
        SpotifyAuthURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 400,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(#"{ "error": "invalid_grant" }"#.utf8))
        }

        let tokenStore = MemoryTokenStore(token: nil)
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )
        let authorizationURL = try service.authorizationURL()
        let state = URLComponents(url: authorizationURL, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "state" })?
            .value

        do {
            try await service.handleCallback(URL(string: "drivelyrics://spotify-auth?code=callback-code&state=\(state ?? "")")!)
            XCTFail("Expected token request failure")
        } catch SpotifyAuthError.tokenRequestFailed(let statusCode) {
            XCTAssertEqual(statusCode, 400)
            XCTAssertEqual(tokenStore.savedTokens.count, 0)
        } catch {
            XCTFail("Expected token request failure, got \(error)")
        }
    }

    func testCallbackWithoutRefreshTokenDoesNotSaveToken() async throws {
        SpotifyAuthURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data("""
            {
              "access_token": "initial-access-token",
              "expires_in": 3600
            }
            """.utf8)
            return (response, data)
        }

        let tokenStore = MemoryTokenStore(token: nil)
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )
        let authorizationURL = try service.authorizationURL()
        let state = URLComponents(url: authorizationURL, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "state" })?
            .value

        do {
            try await service.handleCallback(URL(string: "drivelyrics://spotify-auth?code=callback-code&state=\(state ?? "")")!)
            XCTFail("Expected missing refresh token")
        } catch SpotifyAuthError.missingRefreshToken {
            XCTAssertEqual(tokenStore.savedTokens.count, 0)
        } catch {
            XCTFail("Expected missing refresh token, got \(error)")
        }
    }

    func testCallbackRejectsAuthorizationError() async throws {
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            )
        )

        do {
            try await service.handleCallback(URL(string: "drivelyrics://spotify-auth?error=access_denied")!)
            XCTFail("Expected authorization denied")
        } catch SpotifyAuthError.authorizationDenied(let reason) {
            XCTAssertEqual(reason, "access_denied")
        } catch {
            XCTFail("Expected authorization denied, got \(error)")
        }
    }

    func testValidAccessTokenReturnsStoredTokenWhenFresh() async throws {
        let tokenStore = MemoryTokenStore(
            token: SpotifyToken(
                accessToken: "fresh-access-token",
                refreshToken: "refresh-token",
                expiresAt: Date().addingTimeInterval(3600)
            )
        )
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )

        let accessToken = try await service.validAccessToken()

        XCTAssertEqual(accessToken, "fresh-access-token")
        XCTAssertEqual(tokenStore.savedTokens.count, 0)
    }

    func testValidAccessTokenRefreshesExpiredTokenAndPreservesRefreshTokenWhenOmitted() async throws {
        SpotifyAuthURLProtocolStub.requestHandler = { request in
            let body = request.formBodyString()
            XCTAssertTrue(body.contains("grant_type=refresh_token"))
            XCTAssertTrue(body.contains("refresh_token=old-refresh-token"))

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            let data = Data("""
            {
              "access_token": "new-access-token",
              "expires_in": 3600
            }
            """.utf8)
            return (response, data)
        }

        let tokenStore = MemoryTokenStore(
            token: SpotifyToken(
                accessToken: "expired-access-token",
                refreshToken: "old-refresh-token",
                expiresAt: Date().addingTimeInterval(-10)
            )
        )
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )

        let accessToken = try await service.validAccessToken()

        XCTAssertEqual(accessToken, "new-access-token")
        XCTAssertEqual(tokenStore.savedTokens.last?.refreshToken, "old-refresh-token")
    }

    func testFailedRefreshDoesNotOverwriteStoredToken() async throws {
        SpotifyAuthURLProtocolStub.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 401,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            return (response, Data(#"{ "error": "invalid_token" }"#.utf8))
        }

        let expiredToken = SpotifyToken(
            accessToken: "expired-access-token",
            refreshToken: "old-refresh-token",
            expiresAt: Date().addingTimeInterval(-10)
        )
        let tokenStore = MemoryTokenStore(token: expiredToken)
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )

        do {
            _ = try await service.validAccessToken()
            XCTFail("Expected refresh failure")
        } catch SpotifyAuthError.tokenRequestFailed(let statusCode) {
            XCTAssertEqual(statusCode, 401)
            XCTAssertEqual(try tokenStore.loadToken(), expiredToken)
            XCTAssertEqual(tokenStore.savedTokens.count, 0)
        } catch {
            XCTFail("Expected refresh failure, got \(error)")
        }
    }

    func testExpiredTokenWithoutRefreshTokenThrowsExplicitError() async throws {
        let tokenStore = MemoryTokenStore(
            token: SpotifyToken(
                accessToken: "expired-access-token",
                refreshToken: "",
                expiresAt: Date().addingTimeInterval(-10)
            )
        )
        let service = SpotifyAuthService(
            configuration: SpotifyAuthConfiguration(
                clientID: "client-id",
                redirectURI: URL(string: "drivelyrics://spotify-auth")!
            ),
            tokenStore: tokenStore,
            session: URLSession.spotifyAuthStubbed
        )

        do {
            _ = try await service.validAccessToken()
            XCTFail("Expected missing refresh token")
        } catch SpotifyAuthError.missingRefreshToken {
            // Expected.
        } catch {
            XCTFail("Expected missing refresh token, got \(error)")
        }
    }
}

private extension URLRequest {
    func formBodyString() -> String {
        if let httpBody {
            return String(data: httpBody, encoding: .utf8) ?? ""
        }

        guard let stream = httpBodyStream else { return "" }
        stream.open()
        defer { stream.close() }

        var data = Data()
        let bufferSize = 1024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { buffer.deallocate() }

        while stream.hasBytesAvailable {
            let count = stream.read(buffer, maxLength: bufferSize)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }

        return String(data: data, encoding: .utf8) ?? ""
    }
}

private final class MemoryTokenStore: TokenStore, @unchecked Sendable {
    private var token: SpotifyToken?
    private(set) var savedTokens: [SpotifyToken] = []

    init(token: SpotifyToken?) {
        self.token = token
    }

    func loadToken() throws -> SpotifyToken? {
        token
    }

    func saveToken(_ token: SpotifyToken) throws {
        self.token = token
        savedTokens.append(token)
    }

    func clearToken() throws {
        token = nil
    }
}

private final class SpotifyAuthURLProtocolStub: URLProtocol {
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
    static var spotifyAuthStubbed: URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SpotifyAuthURLProtocolStub.self]
        return URLSession(configuration: configuration)
    }
}
