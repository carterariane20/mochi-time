// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MochiTime",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MochiTime",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
