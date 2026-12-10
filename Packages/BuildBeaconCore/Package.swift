// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BuildBeaconCore",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "BuildBeaconCore", targets: ["BuildBeaconCore"])
    ],
    targets: [
        .target(
            name: "BuildBeaconCore",
            path: "Sources/BuildBeaconCore"
        ),
        .testTarget(
            name: "BuildBeaconCoreTests",
            dependencies: ["BuildBeaconCore"],
            path: "Tests/BuildBeaconCoreTests"
        )
    ]
)
