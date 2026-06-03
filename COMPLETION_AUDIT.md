# DriveLyrics Completion Audit

This audit maps the requested DriveLyrics objective to current repository evidence. It is intentionally source-based because this workspace cannot run Swift or Xcode tooling on Windows.

## Implemented Evidence

| Requirement | Current evidence |
| --- | --- |
| SwiftUI app shell named DriveLyrics | `DriveLyricsApp/DriveLyricsApp.swift`, `project.yml` target `DriveLyrics` |
| Original, non-Spotify UI | `DriveLyricsApp/Views/LoginView.swift`, `DriveLyricsApp/Views/NowPlayingLyricsView.swift`, `DriveLyricsApp/Views/SettingsView.swift`, `DriveLyricsApp/Views/DebugView.swift` |
| Spotify Authorization Code with PKCE | `Sources/DriveLyricsCore/SpotifyAuthService.swift`; tests in `SpotifyAuthServiceTests.swift` |
| Required Spotify scopes | `SpotifyAuthConfiguration` default scopes and auth URL tests |
| Keychain token storage and refresh | `Sources/DriveLyricsCore/KeychainTokenStore.swift`, `SpotifyAuthService.validAccessToken()` |
| Spotify Web API playback polling | `Sources/DriveLyricsCore/SpotifyPlaybackService.swift` polls `/v1/me/player/currently-playing` |
| Playback metadata extraction | `SpotifyPlaybackServiceTests.swift` covers id, title, artist, album, artwork, duration, progress, play state, ISRC |
| Track/pause/resume/seek/start/stop detection | `LyricsSyncEngine.transition(...)`, `LyricsSyncEngineTests.swift` |
| Lyrics provider abstraction | `Sources/DriveLyricsCore/LyricsProvider.swift` |
| Mock timed lyrics | `MockLyricsProvider` in `LyricsProvider.swift` |
| LRCLIB public provider | `LRCLIBLyricsProvider` in `LyricsProvider.swift`; tests in `LRCLIBLyricsProviderTests.swift` |
| Core models | `Sources/DriveLyricsCore/Models.swift` |
| Lyrics sync engine | `Sources/DriveLyricsCore/LyricsSyncEngine.swift`; tests in `LyricsSyncEngineTests.swift` |
| Missing lyrics handling | `LyricsSyncEngine.state(...)`, `NowPlayingLyricsView`, empty lyrics tests |
| Shared App Group state | `Sources/DriveLyricsCore/SharedNowPlayingStore.swift`; tests in `SharedNowPlayingStoreTests.swift` |
| App Group diagnostics | `SharedNowPlayingStore.isUsingStandardDefaultsFallback`, `SettingsView` warning |
| Live Activity and Dynamic Island | `Sources/DriveLyricsCore/LyricActivityAttributes.swift`, `DriveLyricsWidget/LyricActivityWidget.swift`, `DriveLyricsApp/LiveActivityManager.swift` |
| WidgetKit small and medium widget | `DriveLyricsWidget/DriveLyricsWidget.swift` |
| Setup and limitations documentation | `README.md`, `Config/BuildSettings.example.xcconfig` |
| Static validation | `scripts/validate-static.ps1` verifies plist/entitlement XML, required files, test count, public-API safety markers, GitHub Actions wiring, and essential XcodeGen app/widget/package/signing wiring |
| Static validation CI | `.github/workflows/static-validation.yml` runs the PowerShell validator on Windows |
| macOS verification script | `scripts/verify-macos.sh`, `.github/workflows/ios.yml` |

## Constraint Evidence

| Constraint | Current evidence |
| --- | --- |
| No copied Dynamic Lyrics or Spotify UI | Original SwiftUI views and README safety note |
| No private/internal Spotify APIs | Static validator scans source/tests case-insensitively for private API, scraping, and copied-UI markers; playback/auth URLs use public Spotify endpoints |
| Lyrics source abstraction | `LyricsProvider` protocol with `MockLyricsProvider` and `LRCLIBLyricsProvider` |
| CarPlay-safe glanceable surfaces | UI, widget, and Live Activity show title, artist, current lyric, next lyric, and progress without interactive driving controls |

## Remaining Verification Required

The following evidence is still missing because this Windows workspace does not have Swift, XcodeGen, or Xcode available:

1. `bash scripts/verify-macos.sh` succeeds on macOS.
2. `swift test` passes with the current Swift package.
3. `xcodegen generate` creates `DriveLyrics.xcodeproj`.
4. `xcodebuild -scheme DriveLyrics -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build` succeeds.
5. Xcode signing/App Group setup is configured with real `DEVELOPMENT_TEAM`, `SPOTIFY_CLIENT_ID`, and `APP_GROUP_ID` values.

Do not mark the full objective complete until the macOS verification evidence above exists.
