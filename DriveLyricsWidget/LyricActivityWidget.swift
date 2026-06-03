import ActivityKit
import DriveLyricsCore
import Foundation
import SwiftUI
import WidgetKit

@available(iOSApplicationExtension 16.2, *)
struct LyricActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LyricActivity.self) { context in
            LiveActivityLockScreenView(context: context)
                .activityBackgroundTint(Color(red: 0.03, green: 0.06, blue: 0.08))
                .activitySystemActionForegroundColor(.cyan)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.attributes.artist)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.state.currentLyric)
                            .font(.headline)
                            .lineLimit(2)
                        Text(context.state.nextLyric)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        ProgressView(value: context.state.currentLineProgress)
                            .tint(.cyan)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(.cyan)
            } compactTrailing: {
                Text("\(Int(context.state.currentLineProgress * 100))%")
                    .font(.caption2.monospacedDigit())
            } minimal: {
                Image(systemName: "text.quote")
                    .foregroundStyle(.cyan)
            }
        }
    }
}

@available(iOSApplicationExtension 16.2, *)
private struct LiveActivityLockScreenView: View {
    let context: ActivityViewContext<LyricActivity>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.title)
                        .font(.headline)
                        .lineLimit(1)

                    Text(context.attributes.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(context.state.isPlaying ? .cyan : .orange)
            }

            Text(context.state.currentLyric)
                .font(.title3.weight(.bold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            if !context.state.nextLyric.isEmpty {
                Text(context.state.nextLyric)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            ProgressView(value: context.state.currentLineProgress)
                .tint(.cyan)
        }
        .padding()
    }
}
