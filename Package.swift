// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CursorFinder",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "CursorFinder", path: "Sources/CursorFinder")
    ]
)
