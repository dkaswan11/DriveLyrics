import Foundation

public struct LyricsSyncEngine: Sendable {
    public init() {}

    public func state(
        playback: PlaybackState,
        lyrics: [LyricLine],
        now: Date = Date()
    ) -> SyncedLyricsState {
        guard let track = playback.track else { return .empty }

        let sortedLyrics = lyrics.sorted { $0.startTime < $1.startTime }
        let estimatedTime = estimatedPlaybackTime(playback: playback, now: now, durationMS: track.durationMS)

        guard !sortedLyrics.isEmpty else {
            return SyncedLyricsState(
                track: track,
                previousLine: nil,
                currentLine: nil,
                nextLine: nil,
                currentLineProgress: 0,
                estimatedPlaybackTime: estimatedTime,
                isPlaying: playback.isPlaying,
                hasLyrics: false
            )
        }

        let currentIndex = activeLineIndex(in: sortedLyrics, at: estimatedTime)
        let previousLine = currentIndex > 0 ? sortedLyrics[currentIndex - 1] : nil
        let currentLine = sortedLyrics[currentIndex]
        let nextLine = sortedLyrics.indices.contains(currentIndex + 1) ? sortedLyrics[currentIndex + 1] : nil

        return SyncedLyricsState(
            track: track,
            previousLine: previousLine,
            currentLine: currentLine,
            nextLine: nextLine,
            currentLineProgress: currentLineProgress(
                currentLine: currentLine,
                nextLine: nextLine,
                playbackTime: estimatedTime,
                durationMS: track.durationMS
            ),
            estimatedPlaybackTime: estimatedTime,
            isPlaying: playback.isPlaying,
            hasLyrics: true
        )
    }

    public func isSeek(previous: PlaybackState, current: PlaybackState, tolerance: TimeInterval = 3.5) -> Bool {
        guard previous.track?.id == current.track?.id else { return false }
        let expected = estimatedPlaybackTime(playback: previous, now: current.fetchedAt, durationMS: previous.track?.durationMS ?? 0)
        let actual = TimeInterval(current.progressMS) / 1000
        return abs(expected - actual) > tolerance
    }

    public func isTrackChange(previous: PlaybackState?, current: PlaybackState) -> Bool {
        guard let previousID = previous?.track?.id,
              let currentID = current.track?.id
        else { return false }

        return previousID != currentID
    }

    public func transition(previous: PlaybackState?, current: PlaybackState) -> PlaybackTransition {
        guard let previous else {
            return current.track == nil ? .none : .started
        }

        if previous.track == nil, current.track != nil {
            return .started
        }

        if previous.track != nil, current.track == nil {
            return .stopped
        }

        if isTrackChange(previous: previous, current: current) {
            return .trackChanged
        }

        if isSeek(previous: previous, current: current) {
            return .seeked
        }

        if previous.isPlaying, !current.isPlaying {
            return .paused
        }

        if !previous.isPlaying, current.isPlaying {
            return .resumed
        }

        return .none
    }

    private func estimatedPlaybackTime(playback: PlaybackState, now: Date, durationMS: Int) -> TimeInterval {
        let base = TimeInterval(max(0, playback.progressMS)) / 1000
        let elapsed = playback.isPlaying ? max(0, now.timeIntervalSince(playback.fetchedAt)) : 0
        let duration = TimeInterval(max(0, durationMS)) / 1000

        guard duration > 0 else { return max(0, base + elapsed) }
        return min(duration, max(0, base + elapsed))
    }

    private func activeLineIndex(in lyrics: [LyricLine], at playbackTime: TimeInterval) -> Int {
        var low = 0
        var high = lyrics.count - 1
        var result = 0

        while low <= high {
            let mid = (low + high) / 2
            if lyrics[mid].startTime <= playbackTime {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }

        return result
    }

    private func currentLineProgress(
        currentLine: LyricLine,
        nextLine: LyricLine?,
        playbackTime: TimeInterval,
        durationMS: Int
    ) -> Double {
        let endTime = nextLine?.startTime ?? TimeInterval(max(durationMS, 0)) / 1000
        let lineDuration = max(0.25, endTime - currentLine.startTime)
        let elapsed = playbackTime - currentLine.startTime
        return min(1, max(0, elapsed / lineDuration))
    }
}
