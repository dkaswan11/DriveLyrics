import CryptoKit
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Security)
import Security
#endif

public struct SpotifyAuthConfiguration: Sendable {
    public let clientID: String
    public let redirectURI: URL
    public let scopes: [String]

    public init(
        clientID: String,
        redirectURI: URL,
        scopes: [String] = ["user-read-currently-playing", "user-read-playback-state"]
    ) {
        self.clientID = clientID
        self.redirectURI = redirectURI
        self.scopes = scopes
    }
}

public enum SpotifyAuthError: Error {
    case authorizationDenied(String?)
    case invalidCallback
    case missingRefreshToken
    case stateMismatch
    case tokenMissing
    case tokenRequestFailed(Int)
}

public final class SpotifyAuthService: @unchecked Sendable {
    private let configuration: SpotifyAuthConfiguration
    private let tokenStore: any TokenStore
    private let session: URLSession
    private var pendingCodeVerifier: String?
    private var pendingState: String?

    public init(
        configuration: SpotifyAuthConfiguration,
        tokenStore: any TokenStore = KeychainTokenStore(),
        session: URLSession = .shared
    ) {
        self.configuration = configuration
        self.tokenStore = tokenStore
        self.session = session
    }

    public func authorizationURL() throws -> URL {
        let verifier = Self.randomCodeVerifier()
        let state = Self.randomState()
        pendingCodeVerifier = verifier
        pendingState = state

        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: configuration.clientID),
            URLQueryItem(name: "scope", value: configuration.scopes.joined(separator: " ")),
            URLQueryItem(name: "redirect_uri", value: configuration.redirectURI.absoluteString),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: Self.codeChallenge(for: verifier)),
            URLQueryItem(name: "state", value: state)
        ]
        return components.url!
    }

    public func handleCallback(_ url: URL) async throws {
        guard matchesRedirectURI(url) else { throw SpotifyAuthError.invalidCallback }

        let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []

        if let error = queryItems.first(where: { $0.name == "error" })?.value {
            throw SpotifyAuthError.authorizationDenied(error)
        }

        guard let code = queryItems.first(where: { $0.name == "code" })?.value,
            let verifier = pendingCodeVerifier
        else { throw SpotifyAuthError.invalidCallback }

        guard queryItems.first(where: { $0.name == "state" })?.value == pendingState else {
            throw SpotifyAuthError.stateMismatch
        }

        let token = try await exchangeCodeForToken(code: code, verifier: verifier)
        try tokenStore.saveToken(token)
        pendingCodeVerifier = nil
        pendingState = nil
    }

    public func validAccessToken() async throws -> String {
        guard let token = try tokenStore.loadToken() else { throw SpotifyAuthError.tokenMissing }
        if token.isExpired {
            guard !token.refreshToken.isEmpty else { throw SpotifyAuthError.missingRefreshToken }
            let refreshed = try await refreshToken(token.refreshToken)
            try tokenStore.saveToken(refreshed)
            return refreshed.accessToken
        }
        return token.accessToken
    }

    public func signOut() throws {
        try tokenStore.clearToken()
    }

    private func matchesRedirectURI(_ url: URL) -> Bool {
        guard let callback = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let expected = URLComponents(url: configuration.redirectURI, resolvingAgainstBaseURL: false)
        else { return false }

        return callback.scheme == expected.scheme &&
            callback.host == expected.host &&
            callback.path == expected.path
    }

    private func exchangeCodeForToken(code: String, verifier: String) async throws -> SpotifyToken {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.httpBody = formBody([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": configuration.redirectURI.absoluteString,
            "client_id": configuration.clientID,
            "code_verifier": verifier
        ])
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await session.data(for: request)
        try validateTokenResponse(response)
        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
        guard let refreshToken = tokenResponse.refreshToken, !refreshToken.isEmpty else {
            throw SpotifyAuthError.missingRefreshToken
        }

        return SpotifyToken(
            accessToken: tokenResponse.accessToken,
            refreshToken: refreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn))
        )
    }

    private func refreshToken(_ refreshToken: String) async throws -> SpotifyToken {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.httpBody = formBody([
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": configuration.clientID
        ])
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await session.data(for: request)
        try validateTokenResponse(response)
        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
        return SpotifyToken(
            accessToken: tokenResponse.accessToken,
            refreshToken: tokenResponse.refreshToken ?? refreshToken,
            expiresAt: Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn))
        )
    }

    private func formBody(_ values: [String: String]) -> Data {
        values
            .map { key, value in
                "\(urlEncode(key))=\(urlEncode(value))"
            }
            .joined(separator: "&")
            .data(using: .utf8) ?? Data()
    }

    private func urlEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private func validateTokenResponse(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            throw SpotifyAuthError.tokenRequestFailed(http.statusCode)
        }
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String?
        let expiresIn: Int

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
        }
    }

    private static func randomCodeVerifier() -> String {
        randomString(length: 96, alphabet: Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"))
    }

    private static func randomState() -> String {
        randomString(length: 32, alphabet: Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"))
    }

    private static func randomString(length: Int, alphabet: [Character]) -> String {
        guard !alphabet.isEmpty else { return "" }

        #if canImport(Security)
        var bytes = [UInt8](repeating: 0, count: length)
        let status = bytes.withUnsafeMutableBytes { buffer in
            SecRandomCopyBytes(kSecRandomDefault, length, buffer.baseAddress!)
        }
        if status == errSecSuccess {
            return String(bytes.map { alphabet[Int($0) % alphabet.count] })
        }
        #endif

        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in alphabet.randomElement(using: &generator)! })
    }

    private static func codeChallenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
