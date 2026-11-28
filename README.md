# SwiftUIConfigurationFirebase

[![Tests](https://github.com/stalkermv/SwiftUIConfigurationFirebase/actions/workflows/tests.yml/badge.svg)](https://github.com/stalkermv/SwiftUIConfigurationFirebase/actions/workflows/tests.yml)

`FirebaseRemoteConfigProvider` is a `ConfigProvider` for [Firebase Remote Config](https://firebase.google.com/docs/remote-config). It depends only on Apple's [swift-configuration](https://github.com/apple/swift-configuration), so it works with any `ConfigReader`. In a SwiftUI app, pair it with [SwiftUIConfiguration](https://github.com/stalkermv/SwiftUIConfiguration) to read the values in views.

This package does not depend on Firebase. It defines the `FirebaseRemoteConfigClient` protocol and the provider built on it. You connect it to Firebase in one of two ways:

- Use the Firebase SDK package, `SwiftUIConfigurationFirebaseSDK`, which ships a ready client for the `RemoteConfig` class from `firebase-ios-sdk`. That package is not published yet.
- Use your own Firebase build and write a small client yourself (about 100 lines, shown below).

---

## Installation

Pick one of the two routes. Add [SwiftUIConfiguration](https://github.com/stalkermv/SwiftUIConfiguration) as well if you want `@Configuration` in SwiftUI views; the provider itself does not need it.

### Route 1: Firebase SDK package

`SwiftUIConfigurationFirebaseSDK` depends on `firebase-ios-sdk` (12.17.0 or newer) and provides `FirebaseSDKRemoteConfigClient` plus an extra `FirebaseRemoteConfigProvider(remoteConfig:providerName:)` initializer.

```swift
// swift-tools-version: 6.2
dependencies: [
    .package(url: "https://github.com/stalkermv/SwiftUIConfigurationFirebase.git", from: "0.1.0"),
    .package(url: "https://github.com/stalkermv/SwiftUIConfigurationFirebaseSDK.git", from: "0.1.0"),
],
targets: [
    .target(
        name: "MyApp",
        dependencies: [
            .product(name: "FirebaseRemoteConfigProvider", package: "SwiftUIConfigurationFirebase"),
            .product(name: "FirebaseRemoteConfigSDKClient", package: "SwiftUIConfigurationFirebaseSDK"),
        ]
    )
]
```

### Route 2: your own Firebase build

Add only this package. Your app links Firebase however it already does (a binary build, a fork, a different SDK version) and you implement `FirebaseRemoteConfigClient` on top of your `RemoteConfig`.

```swift
// swift-tools-version: 6.2
dependencies: [
    .package(url: "https://github.com/stalkermv/SwiftUIConfigurationFirebase.git", from: "0.1.0"),
],
targets: [
    .target(
        name: "MyApp",
        dependencies: [
            .product(name: "FirebaseRemoteConfigProvider", package: "SwiftUIConfigurationFirebase"),
            // plus your own Firebase target or product that exposes FirebaseRemoteConfig
        ]
    )
]
```

Then add this client to your app. It is the same code as `FirebaseSDKRemoteConfigClient` in the Firebase SDK package:

```swift
import Foundation
import FirebaseRemoteConfig
import FirebaseRemoteConfigProvider

/// A ``FirebaseRemoteConfigClient`` backed by the Firebase SDK's `RemoteConfig`.
public final class FirebaseSDKRemoteConfigClient: @unchecked Sendable, FirebaseRemoteConfigClient {
    public let providerName: String
    private let remoteConfig: RemoteConfig

    /// Creates a client for a `RemoteConfig` instance.
    /// - Parameters:
    ///   - remoteConfig: The Firebase `RemoteConfig` instance to bridge.
    ///   - providerName: A human-readable identifier for the provider built on this client.
    public init(remoteConfig: RemoteConfig, providerName: String = "FirebaseRemoteConfig") {
        self.remoteConfig = remoteConfig
        self.providerName = providerName
    }

    public func rawValue(forKey key: String) -> FirebaseRemoteConfigRawValue? {
        let rcValue = remoteConfig.configValue(forKey: key)
        guard rcValue.source != .static else {
            return nil
        }
        let remoteKeys = Set(remoteConfig.allKeys(from: .remote))
        let defaultKeys = Set(remoteConfig.allKeys(from: .default))
        guard remoteKeys.contains(key) || defaultKeys.contains(key) else {
            return nil
        }
        let mappedSource: FirebaseRemoteConfigValueSource
        switch rcValue.source {
        case .remote:
            mappedSource = .remote
        case .default:
            mappedSource = .default
        case .static:
            return nil
        @unknown default:
            return nil
        }
        return FirebaseRemoteConfigRawValue(
            stringValue: rcValue.stringValue,
            numberValue: rcValue.numberValue.doubleValue,
            dataValue: rcValue.dataValue,
            source: mappedSource
        )
    }

    public func rawSnapshot() -> [String: FirebaseRemoteConfigRawValue] {
        let remoteKeys = remoteConfig.allKeys(from: .remote)
        let defaultKeys = remoteConfig.allKeys(from: .default)
        let allKeys = Set(remoteKeys).union(defaultKeys)
        var result: [String: FirebaseRemoteConfigRawValue] = [:]
        result.reserveCapacity(allKeys.count)
        for key in allKeys {
            if let raw = rawValue(forKey: key) {
                result[key] = raw
            }
        }
        return result
    }

    public func fetchAndActivate() async throws {
        _ = try await remoteConfig.fetchAndActivate()
    }

    public func activate() async throws {
        _ = try await remoteConfig.activate()
    }

    public func updates() -> AsyncThrowingStream<FirebaseRemoteConfigUpdate, Error> {
        let box = SendableRemoteConfigBox(remoteConfig: self.remoteConfig)
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await update in box.remoteConfig.configUpdates {
                        continuation.yield(FirebaseRemoteConfigUpdate(updatedKeys: update.updatedKeys))
                    }
                    continuation.finish()
                } catch {
                    if Task.isCancelled || error is CancellationError {
                        continuation.finish()
                    } else {
                        continuation.finish(throwing: error)
                    }
                }
            }

            continuation.onTermination = { @Sendable _ in
                task.cancel()
            }
        }
    }
}

private struct SendableRemoteConfigBox: @unchecked Sendable {
    let remoteConfig: RemoteConfig
}
```

Create the provider from it:

```swift
let provider = FirebaseRemoteConfigProvider(
    client: FirebaseSDKRemoteConfigClient(remoteConfig: RemoteConfig.remoteConfig())
)
```

---

## Quick Start

### 1. Initialize Firebase and Configure Defaults

Firebase initialization and Remote Config settings remain caller-owned. Configure `FirebaseApp` and any desired defaults or fetch intervals before creating the provider. The example below uses Route 1; with Route 2 build the provider with `FirebaseRemoteConfigProvider(client:)` as shown above.

```swift
import FirebaseCore
import FirebaseRemoteConfig
import FirebaseRemoteConfigProvider
import FirebaseRemoteConfigSDKClient

// 1. Initialize Firebase
FirebaseApp.configure()

// 2. Configure Remote Config defaults & settings
let remoteConfig = RemoteConfig.remoteConfig()
let settings = RemoteConfigSettings()
settings.minimumFetchInterval = 3600 // 1 hour in production
remoteConfig.configSettings = settings
remoteConfig.setDefaults([
    "app.theme.primaryColor": "#007AFF" as NSString,
    "feature.newCheckout.enabled": "true" as NSString,
    "limits.maxUploadCount": 10 as NSNumber,
])

// 3. Instantiate the provider
let provider = FirebaseRemoteConfigProvider(remoteConfig: remoteConfig)
```

### 2. Use with `ConfigReader`

```swift
import Configuration

let reader = ConfigReader(providers: [provider])
let isNewCheckoutEnabled = reader.bool(forKey: "feature.newCheckout.enabled", default: false)
```

### 3. Use in SwiftUI views

With [SwiftUIConfiguration](https://github.com/stalkermv/SwiftUIConfiguration), wrap the reader in a `ConfigurationReaderReference` and read the values with `@Configuration`:

```swift
import SwiftUIConfiguration

extension ConfigurationValues {
    @ConfigurationEntry
    var newCheckout: ConfigurationKey<Bool> = .init("feature.newCheckout.enabled", default: false)
}

ContentView()
    .configurationReader(ConfigurationReaderReference(reader))
```

---

## Value Encodings and Type Mappings

Keys are encoded using standard dot notation: `AbsoluteConfigKey.components.joined(separator: ".")`.
Keys with context are explicitly rejected with `FirebaseRemoteConfigProviderError.unsupportedContext`, as Firebase Remote Config does not support per-key contextual lookups.

The adapter maps requested upstream `ConfigType`s using Firebase's typed accessors:

| `ConfigType` | Firebase Representation | Parsing & Validation Rules |
| :--- | :--- | :--- |
| `.string` | `stringValue` | Direct string value. |
| `.bool` | `stringValue` | Strict case-insensitive `"true"` or `"false"`. Loose boolean coercions are rejected with `invalidValue`. |
| `.int` | `numberValue` (`NSNumber`) | Must be finite, integral (`rounded(.towardZero) == value`), and within safe `Int` bounds (`Double(Int.min) <= value < -Double(Int.min)`). |
| `.double` | `numberValue.doubleValue` | Must be a finite 64-bit floating point number. |
| `.bytes` | `stringValue` | Base64-encoded string decoded into `[UInt8]`. Malformed base64 throws `invalidBase64`. |
| `.stringArray` | `dataValue` | UTF-8 JSON array of strings: `["a", "b", "c"]`. |
| `.intArray` | `dataValue` | UTF-8 JSON array of integral numbers: `[1, 2, 3]`. |
| `.doubleArray` | `dataValue` | UTF-8 JSON array of numbers: `[1.5, 2.5, 3.5]`. |
| `.boolArray` | `dataValue` | UTF-8 JSON array of booleans: `[true, false]`. |
| `.byteChunkArray` | `dataValue` | UTF-8 JSON array of base64-encoded strings: `["aGVsbG8=", "d29ybGQ="]`. |

---

## Fetch and Real-Time Updates

### Explicit Fetch and Activation

- `fetchAndActivate()`: Awaits the client's `fetchAndActivate()` operation.
- `fetchValue(forKey:type:)`: Calls `fetchAndActivate()` before reading the key, ensuring the caller never observes fetched-but-inactive data.

### Real-Time Updates (`watchValue` and `watchSnapshot`)

Real-time config watching consumes the stream returned by `FirebaseRemoteConfigClient.updates()`. The Firebase SDK client feeds it from `RemoteConfig.configUpdates`:

- Requires enabling the **Firebase Remote Config Realtime API** in your Google Cloud Console.
- Initial values/snapshots are yielded immediately.
- `activate()` is called before each update is read, ensuring stale values are never emitted.
- Unrelated key updates are filtered out.
- Removed keys yield `LookupResult(encodedKey: key, value: nil)`.
- Task cancellation stops iteration cleanly and removes the underlying listener registration.

### Immutable Snapshots

`FirebaseRemoteConfigSnapshot` captures an immutable dictionary of active and default configuration values at the moment of snapshot creation. Subsequent mutations in Remote Config do not affect existing snapshots.

---

## Security Boundary

> [!WARNING]
> **Firebase Remote Config is not a secret store.**
> All Remote Config parameter values and defaults are accessible to the client app binary and unauthenticated network traffic. Never store sensitive credentials, private keys, or confidential tokens in Remote Config. All returned `ConfigValue` instances have `isSecret == false`.

---

## Error Handling

`FirebaseRemoteConfigProviderError` conforms to `Error`, `Sendable`, `Equatable`, `CustomStringConvertible`, and `LocalizedError`:

- `.emptyKey`: The configuration key has no components.
- `.unsupportedContext(key:)`: The configuration key specifies per-key context.
- `.invalidValue(key:requested:)`: Value failed type conversion.
- `.invalidJSON(key:requested:)`: Parameter data is not valid UTF-8 JSON matching the requested array type.
- `.invalidBase64(key:)`: Parameter string failed Base64 decoding.

---

## Requirements

- Swift 6.2 or newer (Xcode 26.2 or newer)
- iOS 18, macOS 15, tvOS 18, watchOS 11, visionOS 2
- [swift-configuration](https://github.com/apple/swift-configuration) 1.2.1 or newer
- For route 1: [firebase-ios-sdk](https://github.com/firebase/firebase-ios-sdk) 12.17.0 or newer

## License

MIT. See [LICENSE](LICENSE).
