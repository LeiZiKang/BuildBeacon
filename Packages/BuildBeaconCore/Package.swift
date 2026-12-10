// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BuildBeaconCore",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "BuildBeaconCore", targets: ["BuildBeaconCore"]),
        .executable(name: "buildbeacon", targets: ["BuildBeaconCLI"])
    ],
    targets: [
        .target(
            name: "BuildBeaconCore",
            path: "Sources/BuildBeaconCore"
        ),
        .executableTarget(
            name: "BuildBeaconCLI",
            dependencies: ["BuildBeaconCore"],
            path: "Sources/BuildBeaconCLI"
        ),
        .testTarget(
            name: "BuildBeaconCoreTests",
            dependencies: ["BuildBeaconCore"],
            path: "Tests/BuildBeaconCoreTests"
        )
    ]
)
