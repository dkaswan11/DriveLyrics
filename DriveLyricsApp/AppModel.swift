import DriveLyricsCore
import Foundation
import SwiftUI
import UIKit

@MainActor
final class AppModel: ObservableObject {
    @Published var isSignedIn = false
    @Published var authError: String?
    @Published var controller: DriveLyricsController?
    @Published var selectedLyricsSource: LyricsSource {
        didSet {
            UserDefaults.standard.set(selectedLyricsSource.rawValue, forKey: Self.lyricsSourceKey)
        }
    }

    let liveActivityManager = LiveActivityManager()
    private static let lyricsSourceKey = "DriveLyrics.SelectedLyricsSource"
    private var hasBootstrapped = false

    private let configuration = SpotifyAuthConfiguration(
        clientID: DriveLyricsConfiguration.spotifyClientID,
        redirectURI: DriveLyricsConfiguration.redirectURI
    )

    private lazy var authService = SpotifyAuthService(configuration: configuration)

    init() {
        let savedRawValue = UserDefaults.standard.string(forKey: Self.lyricsSourceKey)
        selectedLyricsSource = savedRawValue.flatMap(LyricsSource.init(rawValue:)) ?? .mock
    }

    enum LyricsSource: String, CaseIterable, Identifiable {
        case mock = "Mock"
        case lrclib = "LRCLIB"

        var id: String { rawValue }
    }

    func bootstrap() async {
        guard !hasBootstrapped else { return }
        hasBootstrapped = true

        do {
            _ = try await authService.validAccessToken()
            isSignedIn = true
            startPlayback()
        } catch SpotifyAuthError.missingRefreshToken {
            isSignedIn = false
            authError = "Please sign in again so DriveLyrics can refresh Spotify access."
        } catch {
            isSignedIn = false
        }
    }

    func signIn() {
        guard !DriveLyricsConfiguration.spotifyClientID.isEmpty else {
            authError = "Add your Spotify client ID in the DriveLyrics build settings before signing in."
            return
        }

        do {
            let url = try authService.authorizationURL()
            UIApplication.shared.open(url)
        } catch {
            authError = "Could not start Spotify sign in."
        }
    }

    func handleCallback(_ url: URL) async {
        do {
            try await authService.handleCallback(url)
            isSignedIn = true
            hasBootstrapped = true
            authError = nil
            startPlayback()
        } catch SpotifyAuthError.authorizationDenied(_) {
            authError = "Spotify sign in was cancelled."
        } catch SpotifyAuthError.invalidCallback {
            authError = "Spotify sign in returned an unexpected callback. Please try again."
        } catch SpotifyAuthError.stateMismatch {
            authError = "Spotify sign in could not be verified. Please try again."
        } catch SpotifyAuthError.missingRefreshToken {
            authError = "Spotify did not return a refresh token. Please try signing in again."
        } catch {
            authError = "Spotify sign in could not be completed."
        }
    }

    func signOut() {
        do {
            try authService.signOut()
            controller?.stop()
            Task { await liveActivityManager.end() }
            controller = nil
            isSignedIn = false
            hasBootstrapped = false
        } catch {
            authError = "Could not clear saved Spotify credentials."
        }
    }

    func restartPlayback() {
        controller?.stop()
        startPlayback()
    }

    func resumeActivePolling() {
        guard isSignedIn else { return }
        if controller == nil {
            startPlayback()
        } else {
            controller?.start()
        }
    }

    func pauseActivePolling() {
        controller?.stop()
    }

    private func startPlayback() {
        let authService = self.authService
        let playbackService = SpotifyPlaybackService {
            try await authService.validAccessToken()
        }

        let provider: any LyricsProvider
        switch selectedLyricsSource {
        case .mock:
            provider = MockLyricsProvider()
        case .lrclib:
            provider = LRCLIBLyricsProvider()
        }

        let controller = DriveLyricsController(
            playbackService: playbackService,
            lyricsProvider: provider,
            sharedStore: SharedNowPlayingStore(suiteName: DriveLyricsConfiguration.appGroupID)
        )
        self.controller = controller
        controller.start()
    }
}
