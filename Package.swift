// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "DriveLyrics",
    platforms: [
        .iOS("16.2"),
        .macOS(.v13)
    ],
    products: [
        .library(name: "DriveLyricsCore", targets: ["DriveLyricsCore"])
    ],
    targets: [
        .target(
            name: "DriveLyricsCore",
            path: "Sources/DriveLyricsCore"
        ),
        .testTarget(
            name: "DriveLyricsCoreTests",
            dependencies: ["DriveLyricsCore"],
            path: "Tests/DriveLyricsCoreTests"
        )
    ]
)
