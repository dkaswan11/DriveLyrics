import DriveLyricsCore
import SwiftUI

@main
struct DriveLyricsApp: App {
    @StateObject private var appModel = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appModel)
                .onOpenURL { url in
                    Task { await appModel.handleCallback(url) }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if appModel.isSignedIn {
                MainTabView()
            } else {
                LoginView()
            }
        }
        .task {
            await appModel.bootstrap()
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .active:
                appModel.resumeActivePolling()
            case .background, .inactive:
                appModel.pauseActivePolling()
            @unknown default:
                break
            }
        }
    }
}
