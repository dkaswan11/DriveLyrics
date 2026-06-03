import DriveLyricsCore
import Foundation

enum DriveLyricsWidgetConfiguration {
    static let appGroupID = resolvedInfoString("AppGroupID") ?? SharedNowPlayingStore.defaultSuiteName

    private static func resolvedInfoString(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
        return trimmed
    }
}
