import Foundation

public final class SharedNowPlayingStore: @unchecked Sendable {
    public static let defaultSuiteName = "group.com.example.drivelyrics"
    public let suiteName: String
    public let isUsingStandardDefaultsFallback: Bool

    private let defaults: UserDefaults
    private let key = "DriveLyrics.SharedNowPlayingSnapshot"

    public init(
        suiteName: String = SharedNowPlayingStore.defaultSuiteName,
        defaultsProvider: (String) -> UserDefaults? = { UserDefaults(suiteName: $0) }
    ) {
        self.suiteName = suiteName
        if let suiteDefaults = defaultsProvider(suiteName) {
            self.defaults = suiteDefaults
            self.isUsingStandardDefaultsFallback = false
        } else {
            self.defaults = .standard
            self.isUsingStandardDefaultsFallback = true
        }
    }

    public func save(_ snapshot: SharedNowPlayingSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }

    public func load() -> SharedNowPlayingSnapshot {
        guard let data = defaults.data(forKey: key),
              let snapshot = try? JSONDecoder().decode(SharedNowPlayingSnapshot.self, from: data)
        else { return .placeholder }

        return snapshot
    }

    public func save(_ state: SyncedLyricsState) {
        guard let track = state.track else {
            save(.placeholder)
            return
        }

        save(
            SharedNowPlayingSnapshot(
                title: track.title,
                artist: track.artist,
                currentLyric: state.currentLine?.text ?? "Lyrics unavailable",
                nextLyric: state.nextLine?.text ?? "",
                isPlaying: state.isPlaying,
                artworkURL: track.artworkURL,
                currentLineProgress: state.currentLineProgress
            )
        )
    }
}
