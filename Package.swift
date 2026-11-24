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
        // Not published yet. Moves to a tag or a GitHub branch once SwiftUIConfiguration is pushed.
        .package(url: "file:///Users/stalkermv/Developer/Xcode/Pet/SwiftUIConfiguration", branch: "finish/apple-configuration-api"),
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
