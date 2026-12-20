// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "WhatsUp",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(name: "WhatsUpCore", targets: ["WhatsUpCore"]),
        .executable(name: "WhatsUp", targets: ["WhatsUpApp"])
    ],
    targets: [
        .target(
            name: "WhatsUpCore",
            path: "Sources/WhatsUpCore",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .executableTarget(
            name: "WhatsUpApp",
            dependencies: ["WhatsUpCore"],
            path: "Sources/WhatsUpApp",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency")
            ]
        ),
        .testTarget(
            name: "WhatsUpCoreTests",
            dependencies: ["WhatsUpCore"],
            path: "Tests/WhatsUpCoreTests"
        )
    ]
)
