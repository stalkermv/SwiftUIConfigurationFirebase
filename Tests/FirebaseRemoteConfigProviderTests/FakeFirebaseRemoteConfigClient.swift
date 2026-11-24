//
//  FakeFirebaseRemoteConfigClient.swift
//  FirebaseRemoteConfigProviderTests
//

import Foundation
import os
@testable import FirebaseRemoteConfigProvider

enum FakeRemoteConfigSource: Sendable, Equatable {
    case remote
    case `default`
    case `static`
}

struct FakeRemoteConfigEntry: Sendable, Equatable {
    var stringValue: String
    var numberValue: Double
    var dataValue: Data
    var source: FakeRemoteConfigSource

    init(
        stringValue: String = "",
        numberValue: Double = 0,
        dataValue: Data = Data(),
        source: FakeRemoteConfigSource = .remote
    ) {
        self.stringValue = stringValue
        self.numberValue = numberValue
        self.dataValue = dataValue
        self.source = source
    }
}

final class FakeFirebaseRemoteConfigClient: @unchecked Sendable, FirebaseRemoteConfigClient {
    let providerName: String

    private struct State {
        var entries: [String: FakeRemoteConfigEntry]
        var fetchAndActivateCallCount: Int = 0
        var activateCallCount: Int = 0
        var fetchAndActivateError: (any Error)? = nil
        var activateError: (any Error)? = nil
        var continuation: AsyncThrowingStream<FirebaseRemoteConfigUpdate, Error>.Continuation? = nil
        var isStreamActive: Bool = false
        var cancellationCount: Int = 0
    }

    private let stateLock: OSAllocatedUnfairLock<State>

    init(
        providerName: String = "FakeFirebaseRemoteConfig",
        entries: [String: FakeRemoteConfigEntry] = [:]
    ) {
        self.providerName = providerName
        self.stateLock = OSAllocatedUnfairLock(
            initialState: State(entries: entries)
        )
    }

    func rawValue(forKey key: String) -> FirebaseRemoteConfigRawValue? {
        stateLock.withLock { state in
            guard let entry = state.entries[key] else {
                return nil
            }
            let mappedSource: FirebaseRemoteConfigValueSource
            switch entry.source {
            case .remote:
                mappedSource = .remote
            case .default:
                mappedSource = .default
            case .static:
                return nil
            }
            return FirebaseRemoteConfigRawValue(
                stringValue: entry.stringValue,
                numberValue: entry.numberValue,
                dataValue: entry.dataValue,
                source: mappedSource
            )
        }
    }

    func rawSnapshot() -> [String: FirebaseRemoteConfigRawValue] {
        stateLock.withLock { state in
            var result: [String: FirebaseRemoteConfigRawValue] = [:]
            for (key, entry) in state.entries {
                let mappedSource: FirebaseRemoteConfigValueSource
                switch entry.source {
                case .remote:
                    mappedSource = .remote
                case .default:
                    mappedSource = .default
                case .static:
                    continue
                }
                result[key] = FirebaseRemoteConfigRawValue(
                    stringValue: entry.stringValue,
                    numberValue: entry.numberValue,
                    dataValue: entry.dataValue,
                    source: mappedSource
                )
            }
            return result
        }
    }

    func fetchAndActivate() async throws {
        let errorToThrow: (any Error)? = stateLock.withLock { state in
            state.fetchAndActivateCallCount += 1
            return state.fetchAndActivateError
        }
        if let errorToThrow {
            throw errorToThrow
        }
    }

    func activate() async throws {
        let errorToThrow: (any Error)? = stateLock.withLock { state in
            state.activateCallCount += 1
            return state.activateError
        }
        if let errorToThrow {
            throw errorToThrow
        }
    }

    func updates() -> AsyncThrowingStream<FirebaseRemoteConfigUpdate, Error> {
        let (stream, continuation) = AsyncThrowingStream<FirebaseRemoteConfigUpdate, Error>.makeStream()
        stateLock.withLock { state in
            state.continuation = continuation
            state.isStreamActive = true
        }

        continuation.onTermination = { @Sendable [stateLock] _ in
            stateLock.withLock { state in
                state.continuation = nil
                state.isStreamActive = false
                state.cancellationCount += 1
            }
        }
        return stream
    }

    // MARK: - Test helpers

    func setEntry(key: String, entry: FakeRemoteConfigEntry) {
        stateLock.withLock { state in
            state.entries[key] = entry
        }
    }

    func removeEntry(key: String) {
        stateLock.withLock { state in
            _ = state.entries.removeValue(forKey: key)
        }
    }

    func setFetchAndActivateError(_ error: (any Error)?) {
        stateLock.withLock { state in
            state.fetchAndActivateError = error
        }
    }

    func setActivateError(_ error: (any Error)?) {
        stateLock.withLock { state in
            state.activateError = error
        }
    }

    func yieldUpdate(updatedKeys: Set<String>) {
        let cont = stateLock.withLock { $0.continuation }
        cont?.yield(FirebaseRemoteConfigUpdate(updatedKeys: updatedKeys))
    }

    func finishStream(throwing error: (any Error)? = nil) {
        let cont = stateLock.withLock { state in
            let c = state.continuation
            state.continuation = nil
            state.isStreamActive = false
            return c
        }
        if let error {
            cont?.finish(throwing: error)
        } else {
            cont?.finish()
        }
    }

    var fetchAndActivateCallCount: Int {
        stateLock.withLock { $0.fetchAndActivateCallCount }
    }

    var activateCallCount: Int {
        stateLock.withLock { $0.activateCallCount }
    }

    var cancellationCount: Int {
        stateLock.withLock { $0.cancellationCount }
    }

    var isStreamActive: Bool {
        stateLock.withLock { $0.isStreamActive }
    }
}
