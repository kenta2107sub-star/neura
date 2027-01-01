// swift-tools-version: 5.9
import PackageDescription

// アプリは Xcode 15.2（Swift 5.9）でもビルドする。
// テストは Swift Testing を使うので、`swift test` は Swift 6 以降で行う。アプリのビルドには使われない。
let package = Package(
    name: "NeuraCore",
    // macOS は Mac 上で `swift test` するための指定。
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "NeuraCore", targets: ["NeuraCore"])],
    targets: [
        .target(name: "NeuraCore"),
        .testTarget(name: "NeuraCoreTests", dependencies: ["NeuraCore"]),
    ],
    swiftLanguageVersions: [.v5]
)
