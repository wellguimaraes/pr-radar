// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PRRadar",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "RadarCore"),
        .executableTarget(name: "PRRadar", dependencies: ["RadarCore"]),
        .testTarget(name: "RadarCoreTests", dependencies: ["RadarCore"])
    ]
)
