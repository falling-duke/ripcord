// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Ripcord",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(name: "Ripcord", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "RipcordTests", dependencies: ["Ripcord"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
