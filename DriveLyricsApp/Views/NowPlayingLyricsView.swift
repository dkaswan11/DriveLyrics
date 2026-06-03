import DriveLyricsCore
import Foundation
import SwiftUI
import WidgetKit

struct NowPlayingLyricsView: View {
    @EnvironmentObject private var appModel: AppModel
    @State private var lastWidgetSignature: String?

    var body: some View {
        ZStack {
            BackgroundArtworkView(url: appModel.controller?.syncedLyrics.track?.artworkURL)

            if let controller = appModel.controller {
                LyricsContentView(controller: controller)
                    .onReceive(controller.$syncedLyrics) { state in
                        appModel.liveActivityManager.update(with: state)
                        reloadWidgetIfCurrentLineChanged(state)
                    }
            } else {
                StatusPanel(title: "Connecting", message: "Preparing Spotify playback.")
            }
        }
    }

    private func reloadWidgetIfCurrentLineChanged(_ state: SyncedLyricsState) {
        let signature = [
            state.track?.id ?? "no-track",
            state.currentLine?.text ?? "",
            state.nextLine?.text ?? "",
            state.isPlaying ? "playing" : "paused"
        ].joined(separator: "|")
        guard signature != lastWidgetSignature else { return }
        lastWidgetSignature = signature
        WidgetCenter.shared.reloadAllTimelines()
    }
}

private struct LyricsContentView: View {
    @ObservedObject var controller: DriveLyricsController

    var body: some View {
        let state = controller.syncedLyrics

        VStack(spacing: 24) {
            Spacer()

            if controller.isLoading {
                StatusPanel(title: "Loading lyrics", message: "Finding synchronized lines for this track.")
            } else if let message = controller.errorMessage {
                StatusPanel(title: "Lyrics unavailable", message: message)
            } else if state.track == nil {
                StatusPanel(title: "No song playing", message: "Start a Spotify track and DriveLyrics will follow along.")
            } else {
                VStack(spacing: 18) {
                    TrackHeader(track: state.track, isPlaying: state.isPlaying)

                    VStack(spacing: 18) {
                        Text(state.previousLine?.text ?? " ")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(.white.opacity(0.48))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        Text(currentLyricText(for: state))
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(0.72)
                            .shadow(radius: 12)

                        Text(state.nextLine?.text ?? " ")
                            .font(.title3.weight(.medium))
                            .foregroundStyle(.white.opacity(0.58))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 24)

                    ProgressView(value: state.currentLineProgress)
                        .tint(.cyan)
                        .padding(.horizontal, 46)
                        .opacity(state.hasLyrics ? 1 : 0.4)
                }
            }

            Spacer()
        }
        .padding(.vertical, 28)
    }

    private func currentLyricText(for state: SyncedLyricsState) -> String {
        if !state.isPlaying, state.track != nil {
            return state.currentLine?.text ?? "Paused"
        }
        return state.currentLine?.text ?? "Instrumental break"
    }
}

private struct TrackHeader: View {
    let track: TrackIdentity?
    let isPlaying: Bool

    var body: some View {
        VStack(spacing: 6) {
            Text(track?.title ?? "Unknown Track")
                .font(.headline)
                .lineLimit(1)

            Text(track?.artist ?? "Unknown Artist")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.72))
                .lineLimit(1)

            Label(isPlaying ? "Playing" : "Paused", systemImage: isPlaying ? "play.fill" : "pause.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(isPlaying ? .cyan : .orange)
                .padding(.top, 2)
        }
        .padding(.horizontal, 24)
    }
}

private struct StatusPanel: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.title2.bold())

            Text(message)
                .font(.body)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 30)
    }
}

private struct BackgroundArtworkView: View {
    let url: URL?

    var body: some View {
        ZStack {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 30)
                        .overlay(.black.opacity(0.48))
                default:
                    LinearGradient(
                        colors: [Color(red: 0.02, green: 0.08, blue: 0.11), Color(red: 0.0, green: 0.0, blue: 0.0)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }

            LinearGradient(
                colors: [.black.opacity(0.2), .black.opacity(0.82)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}
