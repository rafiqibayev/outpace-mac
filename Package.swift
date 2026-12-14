// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Outpace",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Outpace",
            path: "Sources/Outpace"
        )
    ]
)
