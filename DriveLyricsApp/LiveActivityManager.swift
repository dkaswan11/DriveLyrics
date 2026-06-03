import DriveLyricsCore
import Foundation

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

@MainActor
final class LiveActivityManager {
    private var activity: Activity<LyricActivity>?
    private var activeTrackID: String?
    private var lastContentSignature: String?
    private var isIdle = true

    func update(with state: SyncedLyricsState) {
        guard let track = state.track, state.hasLyrics else {
            guard !isIdle else { return }
            isIdle = true
            Task { await end() }
            return
        }

        isIdle = false

        let contentState = LyricActivity.ContentState(
            currentLyric: state.currentLine?.text ?? "Instrumental break",
            nextLyric: state.nextLine?.text ?? "",
            currentLineProgress: state.currentLineProgress,
            isPlaying: state.isPlaying
        )

        let contentSignature = [
            track.id,
            contentState.currentLyric,
            contentState.nextLyric,
            String(progressBucket(for: contentState.currentLineProgress)),
            contentState.isPlaying ? "playing" : "paused"
        ].joined(separator: "|")

        guard contentSignature != lastContentSignature || activeTrackID != track.id else { return }
        lastContentSignature = contentSignature

        Task {
            if let activity, activeTrackID == track.id {
                await activity.update(ActivityContent(state: contentState, staleDate: Date().addingTimeInterval(30)))
            } else {
                if let activity {
                    await activity.end(nil, dismissalPolicy: .immediate)
                }
                let attributes = LyricActivity(title: track.title, artist: track.artist)
                activity = try? Activity.request(
                    attributes: attributes,
                    content: ActivityContent(state: contentState, staleDate: Date().addingTimeInterval(30)),
                    pushType: nil
                )
                activeTrackID = track.id
            }
        }
    }

    func end() async {
        guard let activity else { return }
        await activity.end(nil, dismissalPolicy: .immediate)
        self.activity = nil
        self.activeTrackID = nil
        self.lastContentSignature = nil
        self.isIdle = true
    }

    private func progressBucket(for progress: Double) -> Int {
        Int((min(1, max(0, progress)) * 20).rounded(.down))
    }
}
#else
@MainActor
final class LiveActivityManager {
    func update(with state: SyncedLyricsState) {}
    func end() async {}
}
#endif
