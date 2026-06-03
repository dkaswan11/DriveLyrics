import Combine
import Foundation

@MainActor
public final class DriveLyricsController: ObservableObject {
    @Published public private(set) var playback: PlaybackState = PlaybackState(track: nil, progressMS: 0, isPlaying: false)
    @Published public private(set) var syncedLyrics: SyncedLyricsState = .empty
    @Published public private(set) var isLoading = false
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var lastPlaybackTransition: PlaybackTransition = .none

    private let playbackService: SpotifyPlaybackService
    private let lyricsProvider: any LyricsProvider
    private let sharedStore: SharedNowPlayingStore
    private let syncEngine = LyricsSyncEngine()
    private var currentLyrics: [LyricLine] = []
    private var pollTask: Task<Void, Never>?
    private var tickerTask: Task<Void, Never>?
    private var lastSharedSignature: String?

    public init(
        playbackService: SpotifyPlaybackService,
        lyricsProvider: any LyricsProvider = MockLyricsProvider(),
        sharedStore: SharedNowPlayingStore = SharedNowPlayingStore()
    ) {
        self.playbackService = playbackService
        self.lyricsProvider = lyricsProvider
        self.sharedStore = sharedStore
    }

    public func start() {
        pollTask?.cancel()
        tickerTask?.cancel()

        pollTask = Task { [weak self] in
            guard let self else { return }
            for await event in self.playbackService.poll() {
                switch event {
                case .playback(let state):
                    await self.handlePlayback(state)
                case .failure(let message):
                    self.errorMessage = message
                }
            }
        }

        tickerTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                await self.refreshSyncedState()
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
    }

    public func stop() {
        pollTask?.cancel()
        tickerTask?.cancel()
        pollTask = nil
        tickerTask = nil
    }

    private func handlePlayback(_ state: PlaybackState) async {
        if errorMessage?.hasPrefix("Could not update Spotify playback") == true ||
            errorMessage?.hasPrefix("Spotify playback request failed") == true {
            errorMessage = nil
        }

        let transition = syncEngine.transition(previous: playback, current: state)
        let shouldLoadTrack = transition == .trackChanged || transition == .started
        lastPlaybackTransition = transition
        playback = state

        if shouldLoadTrack {
            currentLyrics = []
            syncedLyrics = .empty
            if let track = state.track {
                isLoading = true
                do {
                    currentLyrics = try await lyricsProvider.fetchLyrics(for: track)
                    errorMessage = nil
                } catch {
                    currentLyrics = []
                    errorMessage = "Lyrics are unavailable for this track."
                }
                isLoading = false
            }
        } else if transition == .stopped {
            currentLyrics = []
            syncedLyrics = .empty
            errorMessage = nil
        } else if transition == .seeked {
            syncedLyrics = .empty
        }

        refreshSyncedState()
    }

    private func refreshSyncedState() {
        syncedLyrics = syncEngine.state(playback: playback, lyrics: currentLyrics)

        let sharedSignature = [
            syncedLyrics.track?.id ?? "no-track",
            syncedLyrics.currentLine?.text ?? "",
            syncedLyrics.nextLine?.text ?? "",
            syncedLyrics.isPlaying ? "playing" : "paused"
        ].joined(separator: "|")

        if sharedSignature != lastSharedSignature {
            sharedStore.save(syncedLyrics)
            lastSharedSignature = sharedSignature
        }
    }
}
