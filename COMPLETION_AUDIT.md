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

## Verification Evidence

GitHub Actions now provides the macOS build evidence that was unavailable in the original Windows-only workspace.

| Check | Evidence |
| --- | --- |
| Windows static validation | GitHub Actions `Static Validation` passed on commit `c9d04f245eac41e21fd9c94e5156f388a620dad5`: https://github.com/dkaswan11/DriveLyrics/actions/runs/26909326741 |
| macOS Swift/Xcode verification | GitHub Actions `iOS` passed on commit `c9d04f245eac41e21fd9c94e5156f388a620dad5`: https://github.com/dkaswan11/DriveLyrics/actions/runs/26909326680 |
| `xcodegen generate` | Covered by `scripts/verify-macos.sh` in the passing `iOS` workflow |
| `swift test` | Covered by `scripts/verify-macos.sh` in the passing `iOS` workflow |
| unsigned iOS simulator build | Covered by `scripts/verify-macos.sh` in the passing `iOS` workflow |

## User Configuration Required

The app still needs real account-specific configuration before a device/App Store-style run:

1. Set `DEVELOPMENT_TEAM`.
2. Set `SPOTIFY_CLIENT_ID`.
3. Set `APP_GROUP_ID`.
4. Create the matching Spotify redirect URI and Apple App Group entitlement in the relevant developer portals.
