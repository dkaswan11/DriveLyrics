import SwiftUI
import DriveLyricsCore

struct SettingsView: View {
    @EnvironmentObject private var appModel: AppModel
    private let sharedStore = SharedNowPlayingStore(suiteName: DriveLyricsConfiguration.appGroupID)

    var body: some View {
        NavigationStack {
            Form {
                Section("Lyrics") {
                    Picker("Provider", selection: $appModel.selectedLyricsSource) {
                        ForEach(AppModel.LyricsSource.allCases) { source in
                            Text(source.rawValue).tag(source)
                        }
                    }
                    .onChange(of: appModel.selectedLyricsSource) { _ in
                        appModel.restartPlayback()
                    }

                    Button("Restart playback polling") {
                        appModel.restartPlayback()
                    }
                }

                Section("Spotify") {
                    Button(role: .destructive) {
                        appModel.signOut()
                    } label: {
                        Text("Sign out")
                    }
                }

                Section("App Group") {
                    Text(DriveLyricsConfiguration.appGroupID)
                        .font(.footnote.monospaced())

                    if sharedStore.isUsingStandardDefaultsFallback {
                        Label("Shared App Group storage is unavailable. Check entitlements before relying on widgets.", systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}
