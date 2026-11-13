// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "PrayBH",
    platforms: [.macOS(.v14)],
    targets: [
        // Bahrain prayer schedule. The AWQAF timetable is a symlink to the
        // file the iOS app ships, so every platform reads one source of truth.
        .target(name: "PrayerCore", path: "Sources/PrayerCore"),
        .executableTarget(
            name: "PrayBH",
            dependencies: ["PrayerCore"],
            path: "Sources/PrayBH"
        ),
        .testTarget(
            name: "PrayerCoreTests",
            dependencies: ["PrayerCore"],
            path: "Tests/PrayerCoreTests"
        ),
    ]
)
