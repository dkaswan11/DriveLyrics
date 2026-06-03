import Foundation

public struct SpotifyToken: Codable, Equatable, Sendable {
    public let accessToken: String
    public let refreshToken: String
    public let expiresAt: Date

    public init(accessToken: String, refreshToken: String, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    public var isExpired: Bool {
        Date() >= expiresAt.addingTimeInterval(-60)
    }
}

public protocol TokenStore: Sendable {
    func loadToken() throws -> SpotifyToken?
    func saveToken(_ token: SpotifyToken) throws
    func clearToken() throws
}

public enum TokenStoreError: Error {
    case unsupportedPlatform
    case encodeFailed
    case unhandledStatus(Int32)
}

#if canImport(Security)
import Security

public final class KeychainTokenStore: TokenStore, @unchecked Sendable {
    private let service: String
    private let account: String

    public init(service: String = "DriveLyrics.Spotify", account: String = "spotify-token") {
        self.service = service
        self.account = account
    }

    public func loadToken() throws -> SpotifyToken? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw TokenStoreError.unhandledStatus(status) }
        guard let data = item as? Data else { return nil }
        return try JSONDecoder().decode(SpotifyToken.self, from: data)
    }

    public func saveToken(_ token: SpotifyToken) throws {
        guard let data = try? JSONEncoder().encode(token) else { throw TokenStoreError.encodeFailed }

        var query = baseQuery()
        let attributes = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)

        if status == errSecItemNotFound {
            query[kSecValueData as String] = data
            let addStatus = SecItemAdd(query as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw TokenStoreError.unhandledStatus(addStatus) }
        } else if status != errSecSuccess {
            throw TokenStoreError.unhandledStatus(status)
        }
    }

    public func clearToken() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw TokenStoreError.unhandledStatus(status)
        }
    }

    private func baseQuery() -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        #if os(iOS)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        #endif

        return query
    }
}
#else
public final class KeychainTokenStore: TokenStore, @unchecked Sendable {
    public init(service: String = "DriveLyrics.Spotify", account: String = "spotify-token") {}
    public func loadToken() throws -> SpotifyToken? { throw TokenStoreError.unsupportedPlatform }
    public func saveToken(_ token: SpotifyToken) throws { throw TokenStoreError.unsupportedPlatform }
    public func clearToken() throws { throw TokenStoreError.unsupportedPlatform }
}
#endif
