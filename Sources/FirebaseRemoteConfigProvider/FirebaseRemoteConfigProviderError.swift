//
//  FirebaseRemoteConfigProviderError.swift
//  FirebaseRemoteConfigProvider
//

import Foundation
import SwiftUIConfiguration

/// Errors thrown by the Firebase Remote Config provider.
public enum FirebaseRemoteConfigProviderError: Error, Sendable, Equatable, CustomStringConvertible, LocalizedError {
    /// The configuration key has no components.
    case emptyKey

    /// The configuration key includes context, which is not supported by Firebase Remote Config.
    case unsupportedContext(key: String)

    /// The Remote Config value could not be converted to the requested type.
    case invalidValue(key: String, requested: ConfigType)

    /// The Remote Config value could not be parsed as a JSON array of the requested type.
    case invalidJSON(key: String, requested: ConfigType)

    /// The Remote Config value could not be decoded as base64-encoded binary data.
    case invalidBase64(key: String)

    public var description: String {
        switch self {
        case .emptyKey:
            return "Configuration key cannot be empty."
        case .unsupportedContext(let key):
            return "Configuration key '\(key)' contains unsupported context. Firebase Remote Config does not support per-key context."
        case .invalidValue(let key, let requested):
            return "Failed to convert Firebase Remote Config value for key '\(key)' to requested type '\(requested)'."
        case .invalidJSON(let key, let requested):
            return "Failed to parse JSON for Firebase Remote Config key '\(key)' to requested array type '\(requested)'."
        case .invalidBase64(let key):
            return "Failed to decode base64 data for Firebase Remote Config key '\(key)'."
        }
    }

    public var errorDescription: String? {
        description
    }
}
