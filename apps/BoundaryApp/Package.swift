// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BoundaryApp",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "BoundaryApp",
            targets: ["BoundaryApp"]
        )
    ],
    dependencies: [
        // Add a local or remote package dependency here if core Boundary types live
        // in another Swift package, e.g.:
        // .package(path: "../BoundaryCore")
    ],
    targets: [
        .target(
            name: "BoundaryApp",
            path: "Sources"
        ),
        .testTarget(
            name: "BoundaryAppTests",
            dependencies: ["BoundaryApp"],
            path: "Tests"
        )
    ]
)
