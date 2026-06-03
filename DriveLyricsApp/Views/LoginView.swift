import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "waveform")
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(.cyan)

            VStack(spacing: 10) {
                Text("DriveLyrics")
                    .font(.largeTitle.bold())

                Text("Glanceable synced lyrics for the Spotify track playing now.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
            }

            Button {
                appModel.signIn()
            } label: {
                Label("Sign in with Spotify", systemImage: "person.crop.circle.badge.checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .padding(.horizontal, 32)

            if let authError = appModel.authError {
                Text(authError)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            Spacer()
        }
        .background {
            LinearGradient(
                colors: [.black, Color(red: 0.03, green: 0.12, blue: 0.16)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .foregroundStyle(.white)
    }
}

