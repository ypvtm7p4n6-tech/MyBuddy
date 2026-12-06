// swift-tools-version:5.9
// Package om de rekenkern (Core) los van Xcode te bouwen en te testen (ook op Linux/CI).
import PackageDescription

let package = Package(
    name: "ChipCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ChipCore", targets: ["ChipCore"])],
    targets: [
        .target(name: "ChipCore", path: "Core"),
        .testTarget(name: "CoreTests", dependencies: ["ChipCore"], path: "Tests/CoreTests"),
    ]
)
