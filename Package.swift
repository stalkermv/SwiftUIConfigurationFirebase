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
        .package(url: "https://github.com/apple/swift-configuration.git", from: "1.2.1"),
    ],
    targets: [
        .target(
            name: "FirebaseRemoteConfigProvider",
            dependencies: [
                .product(name: "Configuration", package: "swift-configuration"),
            ]
        ),
        .testTarget(
            name: "FirebaseRemoteConfigProviderTests",
            dependencies: [
                "FirebaseRemoteConfigProvider",
                .product(name: "Configuration", package: "swift-configuration"),
                .product(name: "ConfigurationTesting", package: "swift-configuration"),
            ]
        ),
    ]
)
