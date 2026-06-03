import Foundation
import XCTest
@testable import DriveLyricsCore

final class SpotifyTokenTests: XCTestCase {
    func testTokenIsExpiredInsideRefreshWindow() {
        let token = SpotifyToken(
            accessToken: "access-token",
            refreshToken: "refresh-token",
            expiresAt: Date().addingTimeInterval(30)
        )

        XCTAssertTrue(token.isExpired)
    }

    func testTokenIsFreshOutsideRefreshWindow() {
        let token = SpotifyToken(
            accessToken: "access-token",
            refreshToken: "refresh-token",
            expiresAt: Date().addingTimeInterval(3600)
        )

        XCTAssertFalse(token.isExpired)
    }
}
