//
//  FirebaseRemoteConfigClient.swift
//  FirebaseRemoteConfigProvider
//

import Foundation

/// Where a Remote Config value came from.
public enum FirebaseRemoteConfigValueSource: Sendable, Equatable {
    /// The value was fetched from the Remote Config backend.
    case remote

    /// The value comes from the in-app defaults.
    case `default`
}

/// A raw Remote Config value in the representations the provider decodes from.
public struct FirebaseRemoteConfigRawValue: Sendable, Equatable {
    /// The value as a string.
    public let stringValue: String

    /// The value as a number.
    public let numberValue: Double

    /// The value as raw bytes, expected to hold UTF-8 JSON for array types.
    public let dataValue: Data

    /// Where the value came from.
    public let source: FirebaseRemoteConfigValueSource

    /// Creates a raw value.
    public init(
        stringValue: String,
        numberValue: Double,
        dataValue: Data,
        source: FirebaseRemoteConfigValueSource
    ) {
        self.stringValue = stringValue
        self.numberValue = numberValue
        self.dataValue = dataValue
        self.source = source
    }
}

/// A real-time update that names the keys that changed.
public struct FirebaseRemoteConfigUpdate: Sendable, Equatable {
    /// The keys whose values changed.
    public let updatedKeys: Set<String>

    /// Creates an update for the given keys.
    public init(updatedKeys: Set<String>) {
        self.updatedKeys = updatedKeys
    }
}

/// The bridge between ``FirebaseRemoteConfigProvider`` and a Firebase Remote Config instance.
///
/// Implement this protocol on top of your own Firebase build, or use the
/// `SwiftUIConfigurationFirebaseSDK` package, which ships an implementation for the Firebase SDK.
public protocol FirebaseRemoteConfigClient: Sendable {
    /// A human-readable name used as the default provider name.
    var providerName: String { get }

    /// Returns the active value for a key, or `nil` when the key has no remote or default value.
    func rawValue(forKey key: String) -> FirebaseRemoteConfigRawValue?

    /// Returns every active value that has a remote or default entry.
    func rawSnapshot() -> [String: FirebaseRemoteConfigRawValue]

    /// Fetches the latest values and activates them.
    func fetchAndActivate() async throws

    /// Activates values that were fetched earlier.
    func activate() async throws

    /// Returns a stream of real-time updates. Cancelling the consumer must stop the underlying listener.
    func updates() -> AsyncThrowingStream<FirebaseRemoteConfigUpdate, Error>
}
