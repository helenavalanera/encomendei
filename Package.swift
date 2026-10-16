// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EncomendasBar",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "EncomendasBar", targets: ["EncomendasBar"]),
        .executable(name: "CoreCheck", targets: ["CoreCheck"])],
    targets: [
        .target(name: "TrackingCore"),
        .executableTarget(name: "EncomendasBar", dependencies: ["TrackingCore"]),
        .executableTarget(name: "CoreCheck", dependencies: ["TrackingCore"])
    ]
)
