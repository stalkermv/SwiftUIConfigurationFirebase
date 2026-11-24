//
//  FirebaseRemoteConfigProvider.swift
//  FirebaseRemoteConfigProvider
//

import Foundation
import os
import SwiftUIConfiguration

/// A configuration provider backed by Firebase Remote Config.
public final class FirebaseRemoteConfigProvider: @unchecked Sendable, ConfigProvider {
    public let providerName: String
    private let client: any FirebaseRemoteConfigClient

    /// Creates a provider on top of a Remote Config client.
    /// - Parameters:
    ///   - client: The client that reads from and updates Firebase Remote Config.
    ///   - providerName: A human-readable identifier for this provider. Defaults to the client's `providerName`.
    public init(
        client: any FirebaseRemoteConfigClient,
        providerName: String? = nil
    ) {
        self.providerName = providerName ?? client.providerName
        self.client = client
    }

    /// Fetches the latest remote configuration and activates it.
    public func fetchAndActivate() async throws {
        try await client.fetchAndActivate()
    }

    /// Returns the current configuration value for the specified key synchronously.
    public func value(forKey key: AbsoluteConfigKey, type: ConfigType) throws -> LookupResult {
        let encodedKey = try FirebaseRemoteConfigValueDecoder.validateKey(key)
        let raw = client.rawValue(forKey: encodedKey)
        return try FirebaseRemoteConfigValueDecoder.decode(key: encodedKey, raw: raw, requestedType: type)
    }

    /// Fetches and activates latest values, then returns the value for the specified key.
    public func fetchValue(forKey key: AbsoluteConfigKey, type: ConfigType) async throws -> LookupResult {
        try await client.fetchAndActivate()
        return try value(forKey: key, type: type)
    }

    /// Returns an immutable snapshot of the current active configuration values.
    public func snapshot() -> any ConfigSnapshot {
        FirebaseRemoteConfigSnapshot(
            providerName: providerName,
            rawValues: client.rawSnapshot()
        )
    }

    /// Monitors a configuration key for real-time value changes.
    public func watchValue<Return: ~Copyable>(
        forKey key: AbsoluteConfigKey,
        type: ConfigType,
        updatesHandler: nonisolated(nonsending) (
            _ updates: ConfigUpdatesAsyncSequence<Result<LookupResult, any Error>, Never>
        ) async throws -> Return
    ) async throws -> Return {
        let encodedKey = try FirebaseRemoteConfigValueDecoder.validateKey(key)

        let initialResult: Result<LookupResult, any Error>
        do {
            let initialRaw = client.rawValue(forKey: encodedKey)
            let initialLookup = try FirebaseRemoteConfigValueDecoder.decode(
                key: encodedKey,
                raw: initialRaw,
                requestedType: type
            )
            initialResult = .success(initialLookup)
        } catch {
            initialResult = .failure(error)
        }

        let (stream, continuation) = AsyncStream.makeStream(of: Result<LookupResult, any Error>.self)
        continuation.yield(initialResult)

        let client = self.client
        let updateStream = client.updates()

        let producerTask = Task {
            do {
                for try await update in updateStream {
                    guard update.updatedKeys.contains(encodedKey) else {
                        continue
                    }
                    do {
                        try await client.activate()
                    } catch {
                        continuation.yield(.failure(error))
                        continuation.finish()
                        return
                    }

                    let raw = client.rawValue(forKey: encodedKey)
                    do {
                        let lookup = try FirebaseRemoteConfigValueDecoder.decode(
                            key: encodedKey,
                            raw: raw,
                            requestedType: type
                        )
                        continuation.yield(.success(lookup))
                    } catch {
                        continuation.yield(.failure(error))
                        continuation.finish()
                        return
                    }
                }
                continuation.finish()
            } catch {
                if Task.isCancelled {
                    continuation.finish()
                } else {
                    continuation.yield(.failure(error))
                    continuation.finish()
                }
            }
        }

        continuation.onTermination = { @Sendable _ in
            producerTask.cancel()
        }

        let sequence = ConfigUpdatesAsyncSequence(stream)
        do {
            let result = try await updatesHandler(sequence)
            producerTask.cancel()
            continuation.finish()
            _ = await producerTask.result
            return result
        } catch {
            producerTask.cancel()
            continuation.finish()
            _ = await producerTask.result
            throw error
        }
    }

    /// Monitors the provider for real-time configuration snapshot updates.
    public func watchSnapshot<Return: ~Copyable>(
        updatesHandler: nonisolated(nonsending) (_ updates: ConfigUpdatesAsyncSequence<any ConfigSnapshot, Never>) async throws -> Return
    ) async throws -> Return {
        let terminalErrorBox = OSAllocatedUnfairLock<Error?>(initialState: nil)

        let initialSnapshot = FirebaseRemoteConfigSnapshot(
            providerName: providerName,
            rawValues: client.rawSnapshot()
        )

        let (stream, continuation) = AsyncStream.makeStream(of: (any ConfigSnapshot).self)
        continuation.yield(initialSnapshot)

        let client = self.client
        let providerName = self.providerName
        let updateStream = client.updates()

        let producerTask = Task {
            do {
                for try await _ in updateStream {
                    guard !Task.isCancelled else { break }
                    do {
                        try await client.activate()
                    } catch {
                        terminalErrorBox.withLock { $0 = error }
                        continuation.finish()
                        return
                    }

                    let snapshot = FirebaseRemoteConfigSnapshot(
                        providerName: providerName,
                        rawValues: client.rawSnapshot()
                    )
                    continuation.yield(snapshot)
                }
                continuation.finish()
            } catch {
                if !Task.isCancelled {
                    terminalErrorBox.withLock { $0 = error }
                }
                continuation.finish()
            }
        }

        continuation.onTermination = { @Sendable _ in
            producerTask.cancel()
        }

        let sequence = ConfigUpdatesAsyncSequence(stream)
        do {
            let result = try await updatesHandler(sequence)
            producerTask.cancel()
            continuation.finish()
            _ = await producerTask.result

            if let terminalError = terminalErrorBox.withLock({ $0 }) {
                throw terminalError
            }

            return result
        } catch {
            producerTask.cancel()
            continuation.finish()
            _ = await producerTask.result
            throw error
        }
    }
}
