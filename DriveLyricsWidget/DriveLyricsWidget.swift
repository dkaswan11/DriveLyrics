import DriveLyricsCore
import Foundation
import SwiftUI
import WidgetKit

struct DriveLyricsEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedNowPlayingSnapshot
}

struct DriveLyricsTimelineProvider: TimelineProvider {
    private let store = SharedNowPlayingStore(suiteName: DriveLyricsWidgetConfiguration.appGroupID)

    func placeholder(in context: Context) -> DriveLyricsEntry {
        DriveLyricsEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (DriveLyricsEntry) -> Void) {
        completion(DriveLyricsEntry(date: Date(), snapshot: store.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DriveLyricsEntry>) -> Void) {
        let entry = DriveLyricsEntry(date: Date(), snapshot: store.load())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(30))))
    }
}

struct DriveLyricsWidget: Widget {
    let kind = "DriveLyricsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DriveLyricsTimelineProvider()) { entry in
            DriveLyricsWidgetView(entry: entry)
        }
        .configurationDisplayName("DriveLyrics")
        .description("Shows the current and next lyric from Spotify playback.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DriveLyricsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DriveLyricsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 8 : 10) {
            HStack(spacing: 8) {
                Image(systemName: entry.snapshot.isPlaying ? "waveform" : "pause.fill")
                    .foregroundStyle(entry.snapshot.isPlaying ? .cyan : .orange)

                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.snapshot.title)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)

                    Text(entry.snapshot.artist)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Text(entry.snapshot.currentLyric)
                .font(family == .systemSmall ? .headline : .title3.weight(.bold))
                .lineLimit(family == .systemSmall ? 3 : 2)
                .minimumScaleFactor(0.72)

            if family == .systemMedium, !entry.snapshot.nextLyric.isEmpty {
                Text(entry.snapshot.nextLyric)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            ProgressView(value: entry.snapshot.currentLineProgress)
                .tint(.cyan)
        }
        .driveLyricsWidgetBackground()
    }
}

private extension View {
    @ViewBuilder
    func driveLyricsWidgetBackground() -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(for: .widget) {
                DriveLyricsWidgetBackground()
            }
        } else {
            padding()
                .background(DriveLyricsWidgetBackground())
        }
    }
}

private struct DriveLyricsWidgetBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.04, green: 0.08, blue: 0.1), .black],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}
