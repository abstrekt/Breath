// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Breath",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Breath", targets: ["Breath"]),
    ],
    targets: [
        // Plain timing logic: techniques, session length, breath clock, quiet hours, reminders.
        .target(name: "BreathCore"),
        // The menu bar app itself (AppKit + SwiftUI).
        .executableTarget(name: "Breath", dependencies: ["BreathCore"]),
        .testTarget(name: "BreathCoreTests", dependencies: ["BreathCore"]),
    ]
)
