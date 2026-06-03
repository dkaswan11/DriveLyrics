import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            NowPlayingLyricsView()
                .tabItem {
                    Label("Lyrics", systemImage: "music.note")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }

            DebugView()
                .tabItem {
                    Label("Debug", systemImage: "ladybug")
                }
        }
    }
}

