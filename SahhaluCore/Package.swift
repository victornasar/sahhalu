// swift-tools-version: 6.0
import PackageDescription

/// Pure logic for Sahhalu: progress, reminder planning, persistence. No UI.
let package = Package(
    name: "SahhaluCore",
    platforms: [.macOS("26.0")],
    products: [
        .library(name: "SahhaluCore", targets: ["SahhaluCore"]),
    ],
    targets: [
        .target(name: "SahhaluCore"),
        .testTarget(
            name: "SahhaluCoreTests",
            dependencies: ["SahhaluCore"]
        ),
    ]
)
