// swift-tools-version: 6.0
import PackageDescription

/// Built without Xcode.app: `./scripts/build-app.sh`
/// Pin SDKROOT via scripts/sdk.sh when CLT's default SDK lacks SwiftUIMacros.
let package = Package(
    name: "sahhalu",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "Sahhalu", targets: ["Sahhalu"]),
    ],
    dependencies: [
        .package(path: "SahhaluCore"),
    ],
    targets: [
        .executableTarget(
            name: "Sahhalu",
            dependencies: [
                .product(name: "SahhaluCore", package: "SahhaluCore"),
            ],
            path: "App",
            exclude: [
                "Info.plist",
                "Sahhalu.entitlements",
            ],
            resources: [
                .copy("Resources"),
            ]
        ),
    ]
)
