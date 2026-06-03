import Foundation
import XCTest
@testable import DriveLyricsCore

final class LyricsSyncEngineTests: XCTestCase {
    private let track = TrackIdentity(
        id: "track-1",
        title: "Test Song",
        artist: "Test Artist",
        durationMS: 30_000
    )

    private let lyrics = [
        LyricLine(startTime: 0, text: "First"),
        LyricLine(startTime: 10, text: "Second"),
        LyricLine(startTime: 20, text: "Third")
    ]

    func testActiveLyricSelection() {
        let engine = LyricsSyncEngine()
        let now = Date()
        let playback = PlaybackState(track: track, progressMS: 12_000, isPlaying: false, fetchedAt: now)

        let state = engine.state(playback: playback, lyrics: lyrics, now: now)

        XCTAssertEqual(state.previousLine?.text, "First")
        XCTAssertEqual(state.currentLine?.text, "Second")
        XCTAssertEqual(state.nextLine?.text, "Third")
    }

    func testProgressInterpolation() {
        let engine = LyricsSyncEngine()
        let now = Date()
        let playback = PlaybackState(track: track, progressMS: 15_000, isPlaying: false, fetchedAt: now)

        let state = engine.state(playback: playback, lyrics: lyrics, now: now)

        XCTAssertEqual(state.currentLineProgress, 0.5, accuracy: 0.001)
    }

    func testSyncedLyricsStateProgressIsClampedForUISafety() {
        let negative = SyncedLyricsState(
            track: track,
            previousLine: nil,
            currentLine: lyrics[0],
            nextLine: lyrics[1],
            currentLineProgress: -0.5,
            estimatedPlaybackTime: 0,
            isPlaying: true,
            hasLyrics: true
        )
        let oversized = SyncedLyricsState(
            track: track,
            previousLine: nil,
            currentLine: lyrics[0],
            nextLine: lyrics[1],
            currentLineProgress: 1.5,
            estimatedPlaybackTime: 0,
            isPlaying: true,
            hasLyrics: true
        )

        XCTAssertEqual(negative.currentLineProgress, 0)
        XCTAssertEqual(oversized.currentLineProgress, 1)
    }

    func testDecodedSyncedLyricsStateProgressIsClampedForUISafety() throws {
        let data = Data("""
        {
          "track": {
            "id": "track-1",
            "title": "Test Song",
            "artist": "Test Artist",
            "album": null,
            "artworkURL": null,
            "durationMS": 30000,
            "isrc": null
          },
          "previousLine": null,
          "currentLine": { "startTime": 0, "text": "First" },
          "nextLine": { "startTime": 10, "text": "Second" },
          "currentLineProgress": 1.5,
          "estimatedPlaybackTime": 0,
          "isPlaying": true,
          "hasLyrics": true
        }
        """.utf8)

        let state = try JSONDecoder().decode(SyncedLyricsState.self, from: data)

        XCTAssertEqual(state.currentLineProgress, 1)
    }

    func testBeforeFirstTimedLyricKeepsFirstLineReadyWithZeroProgress() {
        let engine = LyricsSyncEngine()
        let now = Date()
        let delayedLyrics = [
            LyricLine(startTime: 5, text: "First vocal"),
            LyricLine(startTime: 10, text: "Second vocal")
        ]
        let playback = PlaybackState(track: track, progressMS: 1_000, isPlaying: false, fetchedAt: now)

        let state = engine.state(playback: playback, lyrics: delayedLyrics, now: now)

        XCTAssertNil(state.previousLine)
        XCTAssertEqual(state.currentLine?.text, "First vocal")
        XCTAssertEqual(state.nextLine?.text, "Second vocal")
        XCTAssertEqual(state.currentLineProgress, 0, accuracy: 0.001)
    }

    func testLyricsAreSortedBeforeSelection() {
        let engine = LyricsSyncEngine()
        let now = Date()
        let playback = PlaybackState(track: track, progressMS: 12_000, isPlaying: false, fetchedAt: now)
        let unsorted = [
            LyricLine(startTime: 20, text: "Third"),
            LyricLine(startTime: 0, text: "First"),
            LyricLine(startTime: 10, text: "Second")
        ]

        let state = engine.state(playback: playback, lyrics: unsorted, now: now)

        XCTAssertEqual(state.previousLine?.text, "First")
        XCTAssertEqual(state.currentLine?.text, "Second")
        XCTAssertEqual(state.nextLine?.text, "Third")
    }

    func testPauseDoesNotAdvancePlaybackTime() {
        let engine = LyricsSyncEngine()
        let fetchedAt = Date()
        let now = fetchedAt.addingTimeInterval(10)
        let playback = PlaybackState(track: track, progressMS: 5_000, isPlaying: false, fetchedAt: fetchedAt)

        let state = engine.state(playback: playback, lyrics: lyrics, now: now)

        XCTAssertEqual(state.estimatedPlaybackTime, 5, accuracy: 0.001)
        XCTAssertEqual(state.currentLine?.text, "First")
    }

    func testPlayingAdvancesPlaybackTimeFromFetchDate() {
        let engine = LyricsSyncEngine()
        let fetchedAt = Date()
        let now = fetchedAt.addingTimeInterval(7)
        let playback = PlaybackState(track: track, progressMS: 5_000, isPlaying: true, fetchedAt: fetchedAt)

        let state = engine.state(playback: playback, lyrics: lyrics, now: now)

        XCTAssertEqual(state.estimatedPlaybackTime, 12, accuracy: 0.001)
        XCTAssertEqual(state.currentLine?.text, "Second")
    }

    func testPlaybackTimeClampsAtTrackDuration() {
        let engine = LyricsSyncEngine()
        let fetchedAt = Date()
        let now = fetchedAt.addingTimeInterval(10)
        let playback = PlaybackState(track: track, progressMS: 29_000, isPlaying: true, fetchedAt: fetchedAt)

        let state = engine.state(playback: playback, lyrics: lyrics, now: now)

        XCTAssertEqual(state.estimatedPlaybackTime, 30, accuracy: 0.001)
        XCTAssertEqual(state.currentLine?.text, "Third")
        XCTAssertEqual(state.currentLineProgress, 1, accuracy: 0.001)
    }

    func testSeekDetection() {
        let engine = LyricsSyncEngine()
        let firstFetch = Date()
        let secondFetch = firstFetch.addingTimeInterval(2)
        let previous = PlaybackState(track: track, progressMS: 5_000, isPlaying: true, fetchedAt: firstFetch)
        let current = PlaybackState(track: track, progressMS: 20_000, isPlaying: true, fetchedAt: secondFetch)

        XCTAssertTrue(engine.isSeek(previous: previous, current: current))
        XCTAssertEqual(engine.transition(previous: previous, current: current), .seeked)
    }

    func testSeekDetectionAllowsSmallPollingDrift() {
        let engine = LyricsSyncEngine()
        let firstFetch = Date()
        let secondFetch = firstFetch.addingTimeInterval(2)
        let previous = PlaybackState(track: track, progressMS: 5_000, isPlaying: true, fetchedAt: firstFetch)
        let current = PlaybackState(track: track, progressMS: 7_500, isPlaying: true, fetchedAt: secondFetch)

        XCTAssertFalse(engine.isSeek(previous: previous, current: current))
        XCTAssertEqual(engine.transition(previous: previous, current: current), .none)
    }

    func testTrackChangeResetDetection() {
        let engine = LyricsSyncEngine()
        let previous = PlaybackState(track: track, progressMS: 5_000, isPlaying: true)
        let otherTrack = TrackIdentity(id: "track-2", title: "Other", artist: "Artist", durationMS: 20_000)
        let current = PlaybackState(track: otherTrack, progressMS: 0, isPlaying: true)

        XCTAssertTrue(engine.isTrackChange(previous: previous, current: current))
        XCTAssertEqual(engine.transition(previous: previous, current: current), .trackChanged)
    }

    func testStartedAndStoppedTransitionsAreDistinctFromTrackChange() {
        let engine = LyricsSyncEngine()
        let noTrack = PlaybackState(track: nil, progressMS: 0, isPlaying: false)
        let playing = PlaybackState(track: track, progressMS: 0, isPlaying: true)

        XCTAssertFalse(engine.isTrackChange(previous: noTrack, current: playing))
        XCTAssertEqual(engine.transition(previous: nil, current: playing), .started)
        XCTAssertEqual(engine.transition(previous: noTrack, current: playing), .started)
        XCTAssertEqual(engine.transition(previous: playing, current: noTrack), .stopped)
    }

    func testPauseAndResumeDetection() {
        let engine = LyricsSyncEngine()
        let now = Date()
        let playing = PlaybackState(track: track, progressMS: 5_000, isPlaying: true, fetchedAt: now)
        let paused = PlaybackState(track: track, progressMS: 5_000, isPlaying: false, fetchedAt: now.addingTimeInterval(2))
        let resumed = PlaybackState(track: track, progressMS: 5_000, isPlaying: true, fetchedAt: now.addingTimeInterval(4))

        XCTAssertEqual(engine.transition(previous: playing, current: paused), .paused)
        XCTAssertEqual(engine.transition(previous: paused, current: resumed), .resumed)
    }

    func testEmptyLyricsAreGraceful() {
        let engine = LyricsSyncEngine()
        let now = Date()
        let playback = PlaybackState(track: track, progressMS: 5_000, isPlaying: true, fetchedAt: now)

        let state = engine.state(playback: playback, lyrics: [], now: now)

        XCTAssertFalse(state.hasLyrics)
        XCTAssertNil(state.currentLine)
        XCTAssertEqual(state.currentLineProgress, 0)
    }

    func testMalformedTimestampsAreIgnored() {
        let parsed = LRCTimestampParser.parse("""
        [ar:Metadata Artist]
        [00:01.50]Good line
        [bad]Bad line
        [00:90.00]Impossible seconds
        []Missing timestamp
        [offset:100]
        [00:02.00][00:02.50]Repeated line
        [00:03.00]Another good line
        """)

        XCTAssertEqual(parsed, [
            LyricLine(startTime: 1.5, text: "Good line"),
            LyricLine(startTime: 2.0, text: "Repeated line"),
            LyricLine(startTime: 2.5, text: "Repeated line"),
            LyricLine(startTime: 3.0, text: "Another good line")
        ])
    }
}
