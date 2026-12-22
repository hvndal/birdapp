// swift-tools-version:5.10
// Lets the pure logic in App/Core build and test anywhere (including Linux).
// The iOS app itself is built from project.yml with XcodeGen.
import PackageDescription

let package = Package(
    name: "WildEarCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    targets: [
        .target(name: "WildEar", path: "App/Core"),
        .testTarget(name: "WildEarTests", dependencies: ["WildEar"], path: "Tests"),
    ]
)
