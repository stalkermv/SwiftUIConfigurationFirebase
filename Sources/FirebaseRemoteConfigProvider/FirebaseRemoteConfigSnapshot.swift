//
//  FirebaseRemoteConfigSnapshot.swift
//  FirebaseRemoteConfigProvider
//

import Foundation
import SwiftUIConfiguration

/// An immutable snapshot of configuration values captured from Firebase Remote Config.
public struct FirebaseRemoteConfigSnapshot: Sendable, ConfigSnapshot {
    public let providerName: String
    private let rawValues: [String: FirebaseRemoteConfigRawValue]

    init(providerName: String, rawValues: [String: FirebaseRemoteConfigRawValue]) {
        self.providerName = providerName
        self.rawValues = rawValues
    }

    public func value(forKey key: AbsoluteConfigKey, type: ConfigType) throws -> LookupResult {
        let encodedKey = try FirebaseRemoteConfigValueDecoder.validateKey(key)
        let raw = rawValues[encodedKey]
        return try FirebaseRemoteConfigValueDecoder.decode(key: encodedKey, raw: raw, requestedType: type)
    }
}
