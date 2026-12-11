// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "THExplorer",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "ExplorerCore"),
        .executableTarget(name: "THExplorer", dependencies: ["ExplorerCore"]),
        .testTarget(name: "ExplorerCoreTests", dependencies: ["ExplorerCore"]),
    ]
)
