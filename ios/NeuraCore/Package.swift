// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "NeuraCore",
    // macOS は Mac 上で `swift test` するための指定。
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "NeuraCore", targets: ["NeuraCore"])],
    targets: [
        .target(name: "NeuraCore"),
        .testTarget(name: "NeuraCoreTests", dependencies: ["NeuraCore"]),
    ],
    swiftLanguageModes: [.v6]
)
