//
//  FirebaseRemoteConfigProviderDocTests.swift
//  FirebaseRemoteConfigProviderTests
//

import Foundation
import Testing
import SwiftUIConfiguration
import FirebaseRemoteConfigProvider

@Suite("Public Consumer Compile Tests")
struct FirebaseRemoteConfigProviderDocTests {
    /// A minimal client written only against the public API, the way a consumer with their own Firebase build would write it.
    private struct ExternalClient: FirebaseRemoteConfigClient {
        let providerName = "ExternalClient"

        func rawValue(forKey key: String) -> FirebaseRemoteConfigRawValue? {
            FirebaseRemoteConfigRawValue(
                stringValue: "value",
                numberValue: 1,
                dataValue: Data(),
                source: .remote
            )
        }

        func rawSnapshot() -> [String: FirebaseRemoteConfigRawValue] { [:] }
        func fetchAndActivate() async throws {}
        func activate() async throws {}

        func updates() -> AsyncThrowingStream<FirebaseRemoteConfigUpdate, Error> {
            AsyncThrowingStream { continuation in
                continuation.yield(FirebaseRemoteConfigUpdate(updatedKeys: ["key"]))
                continuation.finish()
            }
        }
    }

    @Test("A provider can be built from a client written outside the module")
    func providerFromExternalClient() {
        let provider = FirebaseRemoteConfigProvider(client: ExternalClient())
        #expect(provider.providerName == "ExternalClient")

        let named = FirebaseRemoteConfigProvider(client: ExternalClient(), providerName: "Custom")
        #expect(named.providerName == "Custom")

        let _: any ConfigProvider = provider
    }

    @Test("Public value types are constructible and comparable")
    func publicValueTypes() {
        let raw = FirebaseRemoteConfigRawValue(
            stringValue: "a",
            numberValue: 2,
            dataValue: Data([1]),
            source: .default
        )
        #expect(raw == raw)
        #expect(raw.source == .default)
        #expect(FirebaseRemoteConfigUpdate(updatedKeys: ["a"]).updatedKeys == ["a"])
    }

    @Test("Public types and signatures are accessible to external consumers")
    func publicSignaturesCompile() {
        let error: FirebaseRemoteConfigProviderError = .emptyKey
        #expect(!error.description.isEmpty)
        #expect(error.errorDescription == error.description)

        let _: [FirebaseRemoteConfigProviderError] = [
            .emptyKey,
            .unsupportedContext(key: "test"),
            .invalidValue(key: "test", requested: .int),
            .invalidJSON(key: "test", requested: .stringArray),
            .invalidBase64(key: "test")
        ]

        let _: (any ConfigProvider)? = nil
        let _: (any ConfigSnapshot)? = nil
        let _: FirebaseRemoteConfigSnapshot? = nil
    }
}
