# DriveLyrics

DriveLyrics is a SwiftUI iOS app scaffold for glanceable, synchronized lyrics for the Spotify track that is currently playing. It uses Spotify's public Web API for authentication, playback metadata, and `progress_ms`, then maps that playback position to timed lyric lines through a provider abstraction.

The UI is intentionally original and minimal: title, artist, current lyric, next lyric, and a small line progress indicator for the app, widget, and Live Activity surfaces.

## What Is Implemented

- Spotify Authorization Code with PKCE.
- Secure token storage through Keychain on Apple platforms.
- Automatic token refresh before expiry.
- `SpotifyPlaybackService` polling every 2 seconds via `URLSession` async/await.
- Public Web API playback parsing for track ID, title, artist, album, artwork URL, duration, progress, play state, and ISRC.
- Polling failures are surfaced as app error messages instead of being treated as an empty playback state.
- `LyricsProvider` abstraction.
- `MockLyricsProvider` with timed sample lyrics.
- `LRCLIBLyricsProvider` using LRCLIB's public `/api/get` endpoint when configured in Settings.
- `LyricsSyncEngine` for playback-time estimation, active line selection, line progress, pause behavior, seek detection, and track changes.
- Playback transition handling distinguishes start, stop, track change, pause, resume, and seek events.
- SwiftUI screens: login, now playing lyrics, settings, and debug.
- App Group backed `SharedNowPlayingStore`.
- WidgetKit small and medium widget source.
- ActivityKit Live Activity and Dynamic Island source.
- Unit tests for sync behavior, timestamp parsing, Spotify auth, playback parsing, LRCLIB parsing, token expiry, and shared widget snapshots.

## Generate The Xcode Project

This repository includes a Swift Package for shared code and a `project.yml` for XcodeGen.

Optional local reference values can be copied from `Config/BuildSettings.example.xcconfig` to `Config/BuildSettings.local.xcconfig`. Keep real team IDs, App Group IDs, and Spotify client IDs out of source control.

1. Install XcodeGen if needed:

   ```sh
   brew install xcodegen
   ```

2. Generate the project:

   ```sh
   xcodegen generate
   ```

3. Open `DriveLyrics.xcodeproj` in Xcode.

You can also add the files manually to an Xcode iOS app target and Widget Extension if you prefer not to use XcodeGen.

## Spotify Developer Setup

1. Create an app at the [Spotify Developer Dashboard](https://developer.spotify.com/dashboard).
2. Add this redirect URI:

   ```text
   drivelyrics://spotify-auth
   ```

3. Set the `SPOTIFY_CLIENT_ID` build setting in `project.yml`, in Xcode, or in your local config reference:

   ```yaml
   SPOTIFY_CLIENT_ID: "your-client-id"
   ```

4. Keep the scopes as:

   ```text
   user-read-currently-playing user-read-playback-state
   ```

DriveLyrics does not use private Spotify endpoints and does not scrape lyrics or playback data.

## App Groups

The app and widget share now-playing state through `UserDefaults(suiteName:)`.

1. In Xcode, enable App Groups for the app target and widget extension.
2. Replace the placeholder group in `project.yml`, in Xcode, or in your local config reference with your real group:

   ```text
   group.com.example.drivelyrics
   ```

3. Regenerate the project if using XcodeGen. The app and widget read `APP_GROUP_ID` from their Info.plist files, and the entitlements use the same build setting.

The Settings screen shows the configured App Group and warns if `UserDefaults(suiteName:)` is unavailable and DriveLyrics has fallen back to standard app defaults. Widgets will not see updates until the App Group entitlement is valid for both targets.

## Replacing Mock Lyrics

`MockLyricsProvider` is the default so the sync engine and UI can be tested without relying on a third-party lyrics source.

`LRCLIBLyricsProvider` is included as an optional provider. It uses LRCLIB's public `/api/get` endpoint and asks for synchronized LRC text using the track title, artist, album, and duration from Spotify.

The selected lyrics provider is stored in user defaults and can be changed from Settings. Changing the provider restarts active playback polling so the new source is used for the current track.

When extending it:

- Use LRCLIB's public documented API only.
- Prefer a documented ISRC lookup if LRCLIB adds one.
- Parse synchronized LRC text with `LRCTimestampParser`.
- Handle missing lyrics, malformed timestamps, attribution, and rate limits gracefully.

## Running Tests

The core tests live in `Tests/DriveLyricsCoreTests`.

From a machine with Swift 5.9+ installed:

```sh
swift test
```

From Xcode, run the `DriveLyricsCoreTests` test target.

For the full macOS verification path:

```sh
bash scripts/verify-macos.sh
```

On Windows, you can still run static validation for plist/entitlement XML, required files, project wiring, and basic safety checks:

```powershell
./scripts/validate-static.ps1
```

The repository includes two GitHub Actions workflows: `.github/workflows/static-validation.yml` runs the PowerShell static checks on Windows, and `.github/workflows/ios.yml` runs the macOS Swift/Xcode verification script.

## Using GitHub Actions Without A Mac

If you do not have local access to macOS, push the repository to GitHub and let the included workflows provide the missing Apple build environment.

1. Install Git for Windows and GitHub CLI.
2. Authenticate GitHub CLI:

   ```powershell
   gh auth login
   ```

3. Push this repository to GitHub.
4. Open the repository's Actions tab and check both workflows:

   - `Static Validation` should pass on `windows-latest`.
   - `iOS` should pass on `macos-15` after installing XcodeGen and running `scripts/verify-macos.sh`.

The `iOS` workflow is the no-local-Mac verification path for `xcodegen generate`, `swift test`, and the unsigned iOS simulator build.

## Limitations

- Spotify does not provide lyrics through the public Web API, so lyrics require an external provider.
- WidgetKit timelines are not suited to sub-second lyric animation; the widget reads the latest shared snapshot and refreshes periodically.
- Live Activities can show glanceable current lyrics, but iOS controls update frequency and presentation. DriveLyrics updates the Live Activity when the visible lyric payload changes or line progress crosses a coarse 5% bucket rather than trying to animate every playback tick.
- CarPlay does not support arbitrary third-party lyric overlays. This project focuses on CarPlay-safe, low-distraction visual design principles for iPhone, StandBy, widgets, and Live Activities.
- Background polling is constrained by iOS. The app polls while active; system surfaces use the shared snapshot.

## Safety And Originality Notes

DriveLyrics uses original UI, original sample lyrics, public Spotify APIs, and Apple-supported frameworks. It does not copy Spotify's app UI, Dynamic Lyrics code/assets, or any private/internal APIs.
