Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $root

$xmlFiles = @(
    "DriveLyricsApp/Info.plist",
    "DriveLyricsWidget/Info.plist",
    "DriveLyricsApp/DriveLyrics.entitlements",
    "DriveLyricsWidget/DriveLyricsWidget.entitlements"
)

foreach ($file in $xmlFiles) {
    [xml](Get-Content -LiteralPath $file -Raw) | Out-Null
    Write-Output "OK XML $file"
}

$requiredFiles = @(
    ".gitignore",
    "Config/BuildSettings.example.xcconfig",
    "Package.swift",
    "project.yml",
    "README.md",
    "COMPLETION_AUDIT.md",
    "Sources/DriveLyricsCore/Models.swift",
    "Sources/DriveLyricsCore/KeychainTokenStore.swift",
    "Sources/DriveLyricsCore/SpotifyAuthService.swift",
    "Sources/DriveLyricsCore/SpotifyPlaybackService.swift",
    "Sources/DriveLyricsCore/LyricsProvider.swift",
    "Sources/DriveLyricsCore/LyricsSyncEngine.swift",
    "Sources/DriveLyricsCore/SharedNowPlayingStore.swift",
    "Sources/DriveLyricsCore/LyricActivityAttributes.swift",
    "DriveLyricsApp/DriveLyricsApp.swift",
    "DriveLyricsApp/AppModel.swift",
    "DriveLyricsApp/Views/LoginView.swift",
    "DriveLyricsApp/Views/NowPlayingLyricsView.swift",
    "DriveLyricsApp/Views/SettingsView.swift",
    "DriveLyricsApp/Views/DebugView.swift",
    "DriveLyricsWidget/DriveLyricsWidget.swift",
    "DriveLyricsWidget/LyricActivityWidget.swift",
    ".github/workflows/ios.yml",
    ".github/workflows/static-validation.yml"
)

foreach ($file in $requiredFiles) {
    if (-not (Test-Path -LiteralPath $file)) {
        throw "Missing required file: $file"
    }
    Write-Output "OK FILE $file"
}

$testFiles = Get-ChildItem -LiteralPath "Tests/DriveLyricsCoreTests" -Filter "*.swift"
if ($testFiles.Count -lt 6) {
    throw "Expected at least 6 Swift test files, found $($testFiles.Count)"
}
Write-Output "OK TEST FILES $($testFiles.Count)"

$package = Get-Content -LiteralPath "Package.swift" -Raw
$packageChecks = @{
    "Swift tools version" = "// swift-tools-version:\s*5\.9"
    "Package name" = "name:\s*""DriveLyrics"""
    "iOS deployment baseline" = "\.iOS\(""16\.2""\)"
    "macOS test baseline" = "\.macOS\(\.v13\)"
    "Core library product" = "\.library\(name:\s*""DriveLyricsCore"",\s*targets:\s*\[""DriveLyricsCore""\]\)"
    "Core target path" = "\.target\(\s*name:\s*""DriveLyricsCore"",\s*path:\s*""Sources/DriveLyricsCore"""
    "Core test target path" = "\.testTarget\(\s*name:\s*""DriveLyricsCoreTests"",\s*dependencies:\s*\[""DriveLyricsCore""\],\s*path:\s*""Tests/DriveLyricsCoreTests"""
}

foreach ($name in $packageChecks.Keys) {
    if (-not [regex]::IsMatch($package, $packageChecks[$name])) {
        throw "Missing Package.swift check: $name"
    }
    Write-Output "OK PACKAGE $name"
}

$project = Get-Content -LiteralPath "project.yml" -Raw
$projectChecks = @{
    "App target" = "DriveLyrics:\s*\r?\n\s*type:\s*application"
    "Widget extension target" = "DriveLyricsWidgetExtension:\s*\r?\n\s*type:\s*app-extension"
    "Widget embedded in app" = "target:\s*DriveLyricsWidgetExtension\s*\r?\n\s*embed:\s*true"
    "Core local package" = "DriveLyricsCore:\s*\r?\n\s*path:\s*\."
    "App Group build setting" = "APP_GROUP_ID:\s*group\.com\.example\.drivelyrics"
    "Spotify client build setting" = "SPOTIFY_CLIENT_ID:"
    "App entitlements" = "CODE_SIGN_ENTITLEMENTS:\s*DriveLyricsApp/DriveLyrics\.entitlements"
    "Widget entitlements" = "CODE_SIGN_ENTITLEMENTS:\s*DriveLyricsWidget/DriveLyricsWidget\.entitlements"
    "Widget extension API only" = "APPLICATION_EXTENSION_API_ONLY:\s*YES"
    "DriveLyrics scheme" = "schemes:\s*\r?\n\s*DriveLyrics:"
}

foreach ($name in $projectChecks.Keys) {
    if (-not [regex]::IsMatch($project, $projectChecks[$name])) {
        throw "Missing project.yml check: $name"
    }
    Write-Output "OK PROJECT $name"
}

$iosWorkflow = Get-Content -LiteralPath ".github/workflows/ios.yml" -Raw
$iosWorkflowChecks = @{
    "macOS runner" = "runs-on:\s*macos-15"
    "Checkout action" = "uses:\s*actions/checkout@v4"
    "Xcode version diagnostic" = "xcodebuild -version"
    "XcodeGen installation" = "brew install xcodegen"
    "macOS verification script" = "bash scripts/verify-macos\.sh"
}

foreach ($name in $iosWorkflowChecks.Keys) {
    if (-not [regex]::IsMatch($iosWorkflow, $iosWorkflowChecks[$name])) {
        throw "Missing iOS workflow check: $name"
    }
    Write-Output "OK IOS WORKFLOW $name"
}

$staticWorkflow = Get-Content -LiteralPath ".github/workflows/static-validation.yml" -Raw
$staticWorkflowChecks = @{
    "Windows runner" = "runs-on:\s*windows-latest"
    "Checkout action" = "uses:\s*actions/checkout@v4"
    "PowerShell shell" = "shell:\s*pwsh"
    "Static validation script" = "\./scripts/validate-static\.ps1"
}

foreach ($name in $staticWorkflowChecks.Keys) {
    if (-not [regex]::IsMatch($staticWorkflow, $staticWorkflowChecks[$name])) {
        throw "Missing static validation workflow check: $name"
    }
    Write-Output "OK STATIC WORKFLOW $name"
}

$metadataFiles = @{
    "App Info.plist" = "DriveLyricsApp/Info.plist"
    "Widget Info.plist" = "DriveLyricsWidget/Info.plist"
    "App entitlements" = "DriveLyricsApp/DriveLyrics.entitlements"
    "Widget entitlements" = "DriveLyricsWidget/DriveLyricsWidget.entitlements"
}

$metadataChecks = @{
    "App URL scheme" = @{
        File = $metadataFiles["App Info.plist"]
        Pattern = "<key>CFBundleURLSchemes</key>\s*<array>\s*<string>drivelyrics</string>"
    }
    "App Live Activity support" = @{
        File = $metadataFiles["App Info.plist"]
        Pattern = "<key>NSSupportsLiveActivities</key>\s*<true/>"
    }
    "App Spotify client placeholder" = @{
        File = $metadataFiles["App Info.plist"]
        Pattern = "<key>SpotifyClientID</key>\s*<string>\$\(SPOTIFY_CLIENT_ID\)</string>"
    }
    "App App Group placeholder" = @{
        File = $metadataFiles["App Info.plist"]
        Pattern = "<key>AppGroupID</key>\s*<string>\$\(APP_GROUP_ID\)</string>"
    }
    "Widget extension point" = @{
        File = $metadataFiles["Widget Info.plist"]
        Pattern = "<key>NSExtensionPointIdentifier</key>\s*<string>com\.apple\.widgetkit-extension</string>"
    }
    "Widget App Group placeholder" = @{
        File = $metadataFiles["Widget Info.plist"]
        Pattern = "<key>AppGroupID</key>\s*<string>\$\(APP_GROUP_ID\)</string>"
    }
    "App App Group entitlement" = @{
        File = $metadataFiles["App entitlements"]
        Pattern = "<key>com\.apple\.security\.application-groups</key>\s*<array>\s*<string>\$\(APP_GROUP_ID\)</string>"
    }
    "Widget App Group entitlement" = @{
        File = $metadataFiles["Widget entitlements"]
        Pattern = "<key>com\.apple\.security\.application-groups</key>\s*<array>\s*<string>\$\(APP_GROUP_ID\)</string>"
    }
    "App unresolved build setting guard" = @{
        File = "DriveLyricsApp/DriveLyricsConfiguration.swift"
        Pattern = "!trimmed\.hasPrefix\(""\$\(""\)"
    }
    "Widget unresolved build setting guard" = @{
        File = "DriveLyricsWidget/DriveLyricsWidgetConfiguration.swift"
        Pattern = "!trimmed\.hasPrefix\(""\$\(""\)"
    }
}

foreach ($name in $metadataChecks.Keys) {
    $check = $metadataChecks[$name]
    $content = Get-Content -LiteralPath $check.File -Raw
    if (-not [regex]::IsMatch($content, $check.Pattern)) {
        throw "Missing Apple metadata check: $name"
    }
    Write-Output "OK METADATA $name"
}

if (Get-Command rg -ErrorAction SilentlyContinue) {
    $privateApiHits = rg -n -i "spclient|internal spotify|private spotify|spotify ui|dynamic lyrics|scrap(e|ing)" Sources DriveLyricsApp DriveLyricsWidget Tests
    if ($LASTEXITCODE -eq 0) {
        throw "Potential private API, scraping, or copied-UI references found:`n$privateApiHits"
    }

    $requiredPatterns = @{
        "Spotify PKCE challenge" = "code_challenge_method"
        "Spotify playback endpoint" = "api.spotify.com/v1/me/player/currently-playing"
        "Lyrics provider protocol" = "protocol LyricsProvider"
        "Mock lyrics provider" = "struct MockLyricsProvider"
        "LRCLIB provider" = "struct LRCLIBLyricsProvider"
        "App Group store" = "SharedNowPlayingStore"
        "Live Activity attributes" = "ActivityAttributes"
        "Live Activity iOS gate" = "os\(iOS\) && canImport\(ActivityKit\)"
        "Live Activity extension availability" = "iOSApplicationExtension 16\.2"
        "Live Activity content API" = "ActivityContent"
        "Live Activity progress clamp" = "self\.currentLineProgress = min\(1, max\(0, currentLineProgress\)\)"
        "Live Activity progress bucket" = "progressBucket\(for: contentState\.currentLineProgress\)"
        "Small widget family" = "systemSmall"
        "Medium widget family" = "systemMedium"
    }

    foreach ($name in $requiredPatterns.Keys) {
        $pattern = $requiredPatterns[$name]
        rg -q $pattern Sources DriveLyricsApp DriveLyricsWidget project.yml
        if ($LASTEXITCODE -ne 0) {
            throw "Missing required static marker: $name ($pattern)"
        }
        Write-Output "OK MARKER $name"
    }
}

Write-Output "Static validation complete."
