import Foundation

#if os(iOS) && canImport(ActivityKit)
import ActivityKit

@available(iOS 16.2, *)
public struct LyricActivity: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var currentLyric: String
        public var nextLyric: String
        public var currentLineProgress: Double
        public var isPlaying: Bool

        public init(currentLyric: String, nextLyric: String, currentLineProgress: Double, isPlaying: Bool) {
            self.currentLyric = currentLyric
            self.nextLyric = nextLyric
            self.currentLineProgress = min(1, max(0, currentLineProgress))
            self.isPlaying = isPlaying
        }
    }

    public var title: String
    public var artist: String

    public init(title: String, artist: String) {
        self.title = title
        self.artist = artist
    }
}
#endif
