// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Kvotvakt",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "KvotvaktCore", linkerSettings: [.linkedLibrary("sqlite3")]),
        .executableTarget(name: "Kvotvakt", dependencies: ["KvotvaktCore"]),
        .testTarget(name: "KvotvaktCoreTests", dependencies: ["KvotvaktCore"]),
    ]
)
