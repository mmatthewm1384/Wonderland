// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AuraPlayerPadModule",
    platforms: [
        .macOS(.v15),
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "AuraPlayerPadModule",
            targets: ["AuraPlayerPadModule"]
        )
    ],
    targets: [
        .target(
            name: "AuraPlayerPadModule",
            path: "Sources/AuraPlayerPadModule",
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .enableUpcomingFeature("StrictConcurrency"),
                .unsafeFlags(["-warnings-as-errors"], .when(configuration: .debug))
            ]
        ),
        .testTarget(
            name: "AuraPlayerPadModuleTests",
            dependencies: ["AuraPlayerPadModule"],
            path: "Tests/AuraPlayerPadModuleTests",
            swiftSettings: [
                .swiftLanguageMode(.v6),
                .enableUpcomingFeature("StrictConcurrency")
            ]
        )
    ]
)
