import Foundation
import SwiftUI

struct DebugView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        NavigationStack {
            List {
                Section("Playback") {
                    LabeledContent("Signed in", value: appModel.isSignedIn ? "Yes" : "No")
                    LabeledContent("Loading", value: appModel.controller?.isLoading == true ? "Yes" : "No")
                    LabeledContent("Error", value: appModel.controller?.errorMessage ?? "None")
                    LabeledContent("Last event", value: appModel.controller?.lastPlaybackTransition.rawValue ?? "none")
                }

                if let state = appModel.controller?.syncedLyrics {
                    Section("Track") {
                        LabeledContent("Title", value: state.track?.title ?? "None")
                        LabeledContent("Artist", value: state.track?.artist ?? "None")
                        LabeledContent("Playing", value: state.isPlaying ? "Yes" : "No")
                        LabeledContent("Position", value: String(format: "%.2fs", state.estimatedPlaybackTime))
                    }

                    Section("Lyrics") {
                        LabeledContent("Previous", value: state.previousLine?.text ?? "")
                        LabeledContent("Current", value: state.currentLine?.text ?? "")
                        LabeledContent("Next", value: state.nextLine?.text ?? "")
                        LabeledContent("Progress", value: String(format: "%.0f%%", state.currentLineProgress * 100))
                    }
                }
            }
            .navigationTitle("Debug")
        }
    }
}
