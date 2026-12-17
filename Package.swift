// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kvoten",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "KvotenCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "Kvoten", dependencies: ["KvotenCore"]),
        .testTarget(name: "KvotenCoreTests", dependencies: ["KvotenCore"]),
    ]
)
