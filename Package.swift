// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SwiftUIConfigurationFirebase",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .tvOS(.v18),
        .watchOS(.v11),
        .visionOS(.v2),
    ],
    products: [
        .library(
            name: "FirebaseRemoteConfigProvider",
            targets: ["FirebaseRemoteConfigProvider"]
        ),
    ],
    dependencies: [
        // Follows the 0.1 branch until SwiftUIConfiguration 0.1.0 is tagged.
        .package(url: "https://github.com/stalkermv/SwiftUIConfiguration.git", branch: "0.1"),
    ],
    targets: [
        .target(
            name: "FirebaseRemoteConfigProvider",
            dependencies: [
                .product(name: "SwiftUIConfiguration", package: "SwiftUIConfiguration"),
            ]
        ),
        .testTarget(
            name: "FirebaseRemoteConfigProviderTests",
            dependencies: [
                "FirebaseRemoteConfigProvider",
                .product(name: "SwiftUIConfigurationTesting", package: "SwiftUIConfiguration"),
            ]
        ),
    ]
)
