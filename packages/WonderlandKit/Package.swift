// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "WonderlandKit",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "AuraDesign",
            targets: ["AuraDesign"]
        ),
        .library(
            name: "CrystalCore",
            targets: ["CrystalCore"]
        )
    ],
    targets: [
        .target(
            name: "AuraDesign",
            path: "Sources/AuraDesign"
        ),
        .target(
            name: "CrystalCore",
            path: "Sources/CrystalCore"
        ),
        .testTarget(
            name: "AuraDesignTests",
            dependencies: ["AuraDesign"],
            path: "Tests/AuraDesignTests"
        ),
        .testTarget(
            name: "CrystalCoreTests",
            dependencies: ["CrystalCore"],
            path: "Tests/CrystalCoreTests"
        )
    ]
)
