// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VocalBridgeSDK",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    products: [
        .library(name: "VocalBridge", targets: ["VocalBridge"]),
    ],
    dependencies: [
        .package(url: "https://github.com/livekit/client-sdk-swift.git", from: "2.13.0"),
    ],
    targets: [
        .target(
            name: "VocalBridge",
            dependencies: [
                .product(name: "LiveKit", package: "client-sdk-swift"),
            ],
            path: "packages/ios/Sources/VocalBridge"
        ),
        .testTarget(
            name: "VocalBridgeTests",
            dependencies: ["VocalBridge"],
            path: "packages/ios/Tests/VocalBridgeTests"
        ),
    ]
)
