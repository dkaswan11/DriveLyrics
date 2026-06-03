import Foundation
import XCTest
@testable import DriveLyricsCore

final class SharedNowPlayingStoreTests: XCTestCase {
    func testSaveAndLoadSnapshot() {
        let suiteName = "DriveLyricsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)
        defaults?.removePersistentDomain(forName: suiteName)

        let store = SharedNowPlayingStore(suiteName: suiteName)
        let snapshot = SharedNowPlayingSnapshot(
            title: "Night Drive",
            artist: "Test Artist",
            currentLyric: "Current line",
            nextLyric: "Next line",
            isPlaying: true,
            updatedAt: Date(timeIntervalSince1970: 42),
            artworkURL: URL(string: "https://example.com/art.jpg"),
            currentLineProgress: 0.4
        )

        store.save(snapshot)

        XCTAssertEqual(store.suiteName, suiteName)
        XCTAssertFalse(store.isUsingStandardDefaultsFallback)
        XCTAssertEqual(store.load(), snapshot)
        defaults?.removePersistentDomain(forName: suiteName)
    }

    func testSnapshotProgressIsClampedForWidgetSafety() {
        let negative = SharedNowPlayingSnapshot(
            title: "Night Drive",
            artist: "Test Artist",
            currentLyric: "Current line",
            nextLyric: "Next line",
            isPlaying: true,
            artworkURL: nil,
            currentLineProgress: -0.3
        )
        let oversized = SharedNowPlayingSnapshot(
            title: "Night Drive",
            artist: "Test Artist",
            currentLyric: "Current line",
            nextLyric: "Next line",
            isPlaying: true,
            artworkURL: nil,
            currentLineProgress: 1.7
        )

        XCTAssertEqual(negative.currentLineProgress, 0)
        XCTAssertEqual(oversized.currentLineProgress, 1)
    }

    func testDecodedSnapshotProgressIsClampedForWidgetSafety() throws {
        let data = Data("""
        {
          "title": "Night Drive",
          "artist": "Test Artist",
          "currentLyric": "Current line",
          "nextLyric": "Next line",
          "isPlaying": true,
          "updatedAt": 42,
          "artworkURL": null,
          "currentLineProgress": 1.7
        }
        """.utf8)

        let snapshot = try JSONDecoder().decode(SharedNowPlayingSnapshot.self, from: data)

        XCTAssertEqual(snapshot.currentLineProgress, 1)
    }

    func testSaveSyncedLyricsStateForWidgetSnapshot() {
        let suiteName = "DriveLyricsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)
        defaults?.removePersistentDomain(forName: suiteName)

        let track = TrackIdentity(
            id: "track",
            title: "Road Song",
            artist: "Example Artist",
            artworkURL: URL(string: "https://example.com/art.jpg"),
            durationMS: 20_000
        )
        let state = SyncedLyricsState(
            track: track,
            previousLine: LyricLine(startTime: 0, text: "Previous"),
            currentLine: LyricLine(startTime: 5, text: "Current"),
            nextLine: LyricLine(startTime: 10, text: "Next"),
            currentLineProgress: 0.25,
            estimatedPlaybackTime: 6.25,
            isPlaying: true,
            hasLyrics: true
        )

        let store = SharedNowPlayingStore(suiteName: suiteName)
        store.save(state)
        let snapshot = store.load()

        XCTAssertEqual(snapshot.title, "Road Song")
        XCTAssertEqual(snapshot.artist, "Example Artist")
        XCTAssertEqual(snapshot.currentLyric, "Current")
        XCTAssertEqual(snapshot.nextLyric, "Next")
        XCTAssertTrue(snapshot.isPlaying)
        XCTAssertEqual(snapshot.currentLineProgress, 0.25)
        defaults?.removePersistentDomain(forName: suiteName)
    }

    func testSaveSyncedLyricsStateClampsProgressForWidgetSnapshot() {
        let suiteName = "DriveLyricsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)
        defaults?.removePersistentDomain(forName: suiteName)

        let track = TrackIdentity(id: "track", title: "Road Song", artist: "Example Artist", durationMS: 20_000)
        let state = SyncedLyricsState(
            track: track,
            previousLine: nil,
            currentLine: LyricLine(startTime: 5, text: "Current"),
            nextLine: nil,
            currentLineProgress: 2.5,
            estimatedPlaybackTime: 6.25,
            isPlaying: true,
            hasLyrics: true
        )

        let store = SharedNowPlayingStore(suiteName: suiteName)
        store.save(state)

        XCTAssertEqual(store.load().currentLineProgress, 1)
        defaults?.removePersistentDomain(forName: suiteName)
    }

    func testSaveEmptySyncedLyricsStateWritesPlaceholderSnapshot() {
        let suiteName = "DriveLyricsTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)
        defaults?.removePersistentDomain(forName: suiteName)

        let store = SharedNowPlayingStore(suiteName: suiteName)
        store.save(.empty)

        XCTAssertEqual(store.load(), .placeholder)
        defaults?.removePersistentDomain(forName: suiteName)
    }

    func testUnavailableSuiteFallsBackToStandardDefaultsAndReportsIt() {
        let store = SharedNowPlayingStore(
            suiteName: "group.unavailable",
            defaultsProvider: { _ in nil }
        )

        XCTAssertEqual(store.suiteName, "group.unavailable")
        XCTAssertTrue(store.isUsingStandardDefaultsFallback)
    }
}
