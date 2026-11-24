//
//  FirebaseRemoteConfigProviderTests.swift
//  FirebaseRemoteConfigProviderTests
//

import Foundation
import Testing
import SwiftUIConfiguration
import SwiftUIConfigurationTesting
@testable import FirebaseRemoteConfigProvider

@Suite("Firebase Remote Config Provider Tests")
struct FirebaseRemoteConfigProviderTests {

    // MARK: - 1. Key Encoding and Validation

    @Test("Dot-separated key encoding")
    func testKeyEncoding() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "feature.auth.enabled": FakeRemoteConfigEntry(
                stringValue: "true",
                numberValue: 1,
                source: .remote
            )
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)
        let key = AbsoluteConfigKey(["feature", "auth", "enabled"])
        let result = try provider.value(forKey: key, type: .bool)
        #expect(result.encodedKey == "feature.auth.enabled")
        #expect(result.value == ConfigValue(.bool(true), isSecret: false))
    }

    @Test("Empty key is rejected with emptyKey error")
    func testEmptyKeyRejected() {
        let fake = FakeFirebaseRemoteConfigClient()
        let provider = FirebaseRemoteConfigProvider(client: fake)
        let emptyKey = AbsoluteConfigKey([])
        #expect(throws: FirebaseRemoteConfigProviderError.emptyKey) {
            try provider.value(forKey: emptyKey, type: .string)
        }
    }

    @Test("Key context is rejected with unsupportedContext error")
    func testUnsupportedContextRejected() {
        let fake = FakeFirebaseRemoteConfigClient()
        let provider = FirebaseRemoteConfigProvider(client: fake)
        let keyWithContext = AbsoluteConfigKey(
            ["api", "endpoint"],
            context: ["env": .string("staging")]
        )
        #expect(throws: FirebaseRemoteConfigProviderError.unsupportedContext(key: "api.endpoint")) {
            try provider.value(forKey: keyWithContext, type: .string)
        }
    }

    // MARK: - 2. Missing Values and Source Handling

    @Test("Missing key returns LookupResult with nil value")
    func testMissingKeyReturnsNil() throws {
        let fake = FakeFirebaseRemoteConfigClient()
        let provider = FirebaseRemoteConfigProvider(client: fake)
        let result = try provider.value(forKey: "missing.key", type: .string)
        #expect(result.encodedKey == "missing.key")
        #expect(result.value == nil)
    }

    @Test("Remote and default sources are present; static source is treated as missing")
    func testSourceHandling() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "remote.key": FakeRemoteConfigEntry(stringValue: "remoteValue", source: .remote),
            "default.key": FakeRemoteConfigEntry(stringValue: "defaultValue", source: .default),
            "static.key": FakeRemoteConfigEntry(stringValue: "staticValue", source: .static)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let remoteResult = try provider.value(forKey: "remote.key", type: .string)
        #expect(remoteResult.value == ConfigValue(.string("remoteValue"), isSecret: false))

        let defaultResult = try provider.value(forKey: "default.key", type: .string)
        #expect(defaultResult.value == ConfigValue(.string("defaultValue"), isSecret: false))

        let staticResult = try provider.value(forKey: "static.key", type: .string)
        #expect(staticResult.encodedKey == "static.key")
        #expect(staticResult.value == nil)

        let snapshot = provider.snapshot()
        #expect(try snapshot.value(forKey: "remote.key", type: .string).value == ConfigValue(.string("remoteValue"), isSecret: false))
        #expect(try snapshot.value(forKey: "default.key", type: .string).value == ConfigValue(.string("defaultValue"), isSecret: false))
        #expect(try snapshot.value(forKey: "static.key", type: .string).value == nil)
    }

    @Test("All decoded ConfigValues have isSecret == false")
    func testIsSecretAlwaysFalse() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "secret.attempt": FakeRemoteConfigEntry(stringValue: "topSecret", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)
        let result = try provider.value(forKey: "secret.attempt", type: .string)
        #expect(result.value?.isSecret == false)
    }

    // MARK: - 3. Scalar Conversions

    @Test("Scalar string conversion")
    func testScalarString() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "str": FakeRemoteConfigEntry(stringValue: "Hello World", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)
        let result = try provider.value(forKey: "str", type: .string)
        #expect(result.value == ConfigValue(.string("Hello World"), isSecret: false))
    }

    @Test("Scalar bool strict parsing")
    func testScalarBool() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "b.true": FakeRemoteConfigEntry(stringValue: "true", source: .remote),
            "b.false": FakeRemoteConfigEntry(stringValue: "false", source: .remote),
            "b.capTrue": FakeRemoteConfigEntry(stringValue: "TRUE", source: .remote),
            "b.capFalse": FakeRemoteConfigEntry(stringValue: "False", source: .remote),
            "b.invalidNum": FakeRemoteConfigEntry(stringValue: "1", source: .remote),
            "b.invalidWord": FakeRemoteConfigEntry(stringValue: "yes", source: .remote),
            "b.empty": FakeRemoteConfigEntry(stringValue: "", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        #expect(try provider.value(forKey: "b.true", type: .bool).value == ConfigValue(.bool(true), isSecret: false))
        #expect(try provider.value(forKey: "b.false", type: .bool).value == ConfigValue(.bool(false), isSecret: false))
        #expect(try provider.value(forKey: "b.capTrue", type: .bool).value == ConfigValue(.bool(true), isSecret: false))
        #expect(try provider.value(forKey: "b.capFalse", type: .bool).value == ConfigValue(.bool(false), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "b.invalidNum", requested: .bool)) {
            try provider.value(forKey: "b.invalidNum", type: .bool)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "b.invalidWord", requested: .bool)) {
            try provider.value(forKey: "b.invalidWord", type: .bool)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "b.empty", requested: .bool)) {
            try provider.value(forKey: "b.empty", type: .bool)
        }
    }

    @Test("Scalar int validation and safe range")
    func testScalarInt() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "int.pos": FakeRemoteConfigEntry(numberValue: 42, source: .remote),
            "int.neg": FakeRemoteConfigEntry(numberValue: -100, source: .remote),
            "int.zero": FakeRemoteConfigEntry(numberValue: 0, source: .remote),
            "int.fractional": FakeRemoteConfigEntry(numberValue: 42.5, source: .remote),
            "int.infinity": FakeRemoteConfigEntry(numberValue: .infinity, source: .remote),
            "int.nan": FakeRemoteConfigEntry(numberValue: .nan, source: .remote),
            "int.outOfBounds": FakeRemoteConfigEntry(numberValue: 1e30, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        #expect(try provider.value(forKey: "int.pos", type: .int).value == ConfigValue(.int(42), isSecret: false))
        #expect(try provider.value(forKey: "int.neg", type: .int).value == ConfigValue(.int(-100), isSecret: false))
        #expect(try provider.value(forKey: "int.zero", type: .int).value == ConfigValue(.int(0), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "int.fractional", requested: .int)) {
            try provider.value(forKey: "int.fractional", type: .int)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "int.infinity", requested: .int)) {
            try provider.value(forKey: "int.infinity", type: .int)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "int.nan", requested: .int)) {
            try provider.value(forKey: "int.nan", type: .int)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "int.outOfBounds", requested: .int)) {
            try provider.value(forKey: "int.outOfBounds", type: .int)
        }
    }

    @Test("Scalar double validation")
    func testScalarDouble() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "d.pos": FakeRemoteConfigEntry(numberValue: 3.14159, source: .remote),
            "d.neg": FakeRemoteConfigEntry(numberValue: -0.001, source: .remote),
            "d.zero": FakeRemoteConfigEntry(numberValue: 0.0, source: .remote),
            "d.infinity": FakeRemoteConfigEntry(numberValue: .infinity, source: .remote),
            "d.nan": FakeRemoteConfigEntry(numberValue: .nan, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        #expect(try provider.value(forKey: "d.pos", type: .double).value == ConfigValue(.double(3.14159), isSecret: false))
        #expect(try provider.value(forKey: "d.neg", type: .double).value == ConfigValue(.double(-0.001), isSecret: false))
        #expect(try provider.value(forKey: "d.zero", type: .double).value == ConfigValue(.double(0.0), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "d.infinity", requested: .double)) {
            try provider.value(forKey: "d.infinity", type: .double)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidValue(key: "d.nan", requested: .double)) {
            try provider.value(forKey: "d.nan", type: .double)
        }
    }

    @Test("Scalar bytes base64 decoding")
    func testScalarBytes() throws {
        let sampleBytes: [UInt8] = [0xde, 0xad, 0xbe, 0xef]
        let base64String = Data(sampleBytes).base64EncodedString()

        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "bytes.valid": FakeRemoteConfigEntry(stringValue: base64String, source: .remote),
            "bytes.invalid": FakeRemoteConfigEntry(stringValue: "not-base-64!!!", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let result = try provider.value(forKey: "bytes.valid", type: .bytes)
        #expect(result.value == ConfigValue(.bytes(sampleBytes), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidBase64(key: "bytes.invalid")) {
            try provider.value(forKey: "bytes.invalid", type: .bytes)
        }
    }

    // MARK: - 4. JSON Array Conversions

    @Test("String array JSON decoding")
    func testStringArray() throws {
        let validJSON = try JSONSerialization.data(withJSONObject: ["apple", "banana", "cherry"], options: [])
        let invalidElementJSON = try JSONSerialization.data(withJSONObject: [1, 2, 3], options: [])
        let malformedData = Data("not json".utf8)

        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "arr.valid": FakeRemoteConfigEntry(dataValue: validJSON, source: .remote),
            "arr.invalidElem": FakeRemoteConfigEntry(dataValue: invalidElementJSON, source: .remote),
            "arr.malformed": FakeRemoteConfigEntry(dataValue: malformedData, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let result = try provider.value(forKey: "arr.valid", type: .stringArray)
        #expect(result.value == ConfigValue(.stringArray(["apple", "banana", "cherry"]), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.invalidElem", requested: .stringArray)) {
            try provider.value(forKey: "arr.invalidElem", type: .stringArray)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.malformed", requested: .stringArray)) {
            try provider.value(forKey: "arr.malformed", type: .stringArray)
        }
    }

    @Test("Int array JSON decoding")
    func testIntArray() throws {
        let validJSON = try JSONSerialization.data(withJSONObject: [10, -20, 30], options: [])
        let fractionalJSON = try JSONSerialization.data(withJSONObject: [10, 20.5, 30], options: [])
        let boolInArrayJSON = try JSONSerialization.data(withJSONObject: [true, false], options: [])

        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "arr.valid": FakeRemoteConfigEntry(dataValue: validJSON, source: .remote),
            "arr.fractional": FakeRemoteConfigEntry(dataValue: fractionalJSON, source: .remote),
            "arr.bools": FakeRemoteConfigEntry(dataValue: boolInArrayJSON, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let result = try provider.value(forKey: "arr.valid", type: .intArray)
        #expect(result.value == ConfigValue(.intArray([10, -20, 30]), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.fractional", requested: .intArray)) {
            try provider.value(forKey: "arr.fractional", type: .intArray)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.bools", requested: .intArray)) {
            try provider.value(forKey: "arr.bools", type: .intArray)
        }
    }

    @Test("Double array JSON decoding")
    func testDoubleArray() throws {
        let validJSON = try JSONSerialization.data(withJSONObject: [1.1, 2.2, 3.3], options: [])
        let boolInArrayJSON = try JSONSerialization.data(withJSONObject: [true, false], options: [])

        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "arr.valid": FakeRemoteConfigEntry(dataValue: validJSON, source: .remote),
            "arr.bools": FakeRemoteConfigEntry(dataValue: boolInArrayJSON, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let result = try provider.value(forKey: "arr.valid", type: .doubleArray)
        #expect(result.value == ConfigValue(.doubleArray([1.1, 2.2, 3.3]), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.bools", requested: .doubleArray)) {
            try provider.value(forKey: "arr.bools", type: .doubleArray)
        }
    }

    @Test("Bool array JSON decoding")
    func testBoolArray() throws {
        let validJSON = try JSONSerialization.data(withJSONObject: [true, false, true], options: [])
        let numbersJSON = try JSONSerialization.data(withJSONObject: [1, 0, 1], options: [])

        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "arr.valid": FakeRemoteConfigEntry(dataValue: validJSON, source: .remote),
            "arr.numbers": FakeRemoteConfigEntry(dataValue: numbersJSON, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let result = try provider.value(forKey: "arr.valid", type: .boolArray)
        #expect(result.value == ConfigValue(.boolArray([true, false, true]), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.numbers", requested: .boolArray)) {
            try provider.value(forKey: "arr.numbers", type: .boolArray)
        }
    }

    @Test("Byte chunk array JSON decoding")
    func testByteChunkArray() throws {
        let chunk1: [UInt8] = [0x01, 0x02]
        let chunk2: [UInt8] = [0x03, 0x04, 0x05]
        let b64_1 = Data(chunk1).base64EncodedString()
        let b64_2 = Data(chunk2).base64EncodedString()
        let validJSON = try JSONSerialization.data(withJSONObject: [b64_1, b64_2], options: [])
        let invalidB64JSON = try JSONSerialization.data(withJSONObject: [b64_1, "not-b64!!!"], options: [])
        let nonStringJSON = try JSONSerialization.data(withJSONObject: [1, 2, 3], options: [])

        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "arr.valid": FakeRemoteConfigEntry(dataValue: validJSON, source: .remote),
            "arr.invalidB64": FakeRemoteConfigEntry(dataValue: invalidB64JSON, source: .remote),
            "arr.nonString": FakeRemoteConfigEntry(dataValue: nonStringJSON, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let result = try provider.value(forKey: "arr.valid", type: .byteChunkArray)
        #expect(result.value == ConfigValue(.byteChunkArray([chunk1, chunk2]), isSecret: false))

        #expect(throws: FirebaseRemoteConfigProviderError.invalidBase64(key: "arr.invalidB64")) {
            try provider.value(forKey: "arr.invalidB64", type: .byteChunkArray)
        }
        #expect(throws: FirebaseRemoteConfigProviderError.invalidJSON(key: "arr.nonString", requested: .byteChunkArray)) {
            try provider.value(forKey: "arr.nonString", type: .byteChunkArray)
        }
    }

    // MARK: - 5. Error Descriptions and Diagnostics

    @Test("Error descriptions conform to CustomStringConvertible and LocalizedError")
    func testErrorDescriptions() {
        let errors: [FirebaseRemoteConfigProviderError] = [
            .emptyKey,
            .unsupportedContext(key: "test.key"),
            .invalidValue(key: "test.key", requested: .int),
            .invalidJSON(key: "test.key", requested: .stringArray),
            .invalidBase64(key: "test.key")
        ]

        for error in errors {
            #expect(!error.description.isEmpty)
            #expect(error.errorDescription == error.description)
            #expect(error.localizedDescription == error.description)
        }
    }

    // MARK: - 6. Fetch Operations

    @Test("fetchAndActivate delegates to client")
    func testFetchAndActivate() async throws {
        let fake = FakeFirebaseRemoteConfigClient()
        let provider = FirebaseRemoteConfigProvider(client: fake)

        #expect(fake.fetchAndActivateCallCount == 0)
        try await provider.fetchAndActivate()
        #expect(fake.fetchAndActivateCallCount == 1)

        struct TestFetchError: Error, Equatable {}
        fake.setFetchAndActivateError(TestFetchError())
        await #expect(throws: TestFetchError.self) {
            try await provider.fetchAndActivate()
        }
        #expect(fake.fetchAndActivateCallCount == 2)
    }

    @Test("fetchValue awaits fetchAndActivate before reading value")
    func testFetchValue() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "greeting": FakeRemoteConfigEntry(stringValue: "Hello", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        #expect(fake.fetchAndActivateCallCount == 0)
        let result = try await provider.fetchValue(forKey: "greeting", type: .string)
        #expect(fake.fetchAndActivateCallCount == 1)
        #expect(result.value == ConfigValue(.string("Hello"), isSecret: false))

        struct TestFetchError: Error, Equatable {}
        fake.setFetchAndActivateError(TestFetchError())
        await #expect(throws: TestFetchError.self) {
            _ = try await provider.fetchValue(forKey: "greeting", type: .string)
        }
    }

    // MARK: - 7. Snapshot Immutability

    @Test("Snapshot is immutable and captures values at snapshot time")
    func testSnapshotImmutability() throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "title": FakeRemoteConfigEntry(stringValue: "Original Title", source: .remote),
            "count": FakeRemoteConfigEntry(numberValue: 10, source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let snapshot = provider.snapshot()
        #expect(snapshot.providerName == fake.providerName)

        // Mutate fake client after snapshot creation
        fake.setEntry(key: "title", entry: FakeRemoteConfigEntry(stringValue: "Mutated Title", source: .remote))
        fake.removeEntry(key: "count")
        fake.setEntry(key: "newKey", entry: FakeRemoteConfigEntry(stringValue: "Brand New", source: .remote))

        // Verify snapshot retains original values
        let titleResult = try snapshot.value(forKey: "title", type: .string)
        #expect(titleResult.value == ConfigValue(.string("Original Title"), isSecret: false))

        let countResult = try snapshot.value(forKey: "count", type: .int)
        #expect(countResult.value == ConfigValue(.int(10), isSecret: false))

        let newKeyResult = try snapshot.value(forKey: "newKey", type: .string)
        #expect(newKeyResult.value == nil)

        // Verify provider live read sees the mutation
        let liveTitle = try provider.value(forKey: "title", type: .string)
        #expect(liveTitle.value == ConfigValue(.string("Mutated Title"), isSecret: false))
    }

    // MARK: - 8. Watch Value

    @Test("watchValue emits initial value immediately")
    func testWatchValueImmediateEmission() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "status": FakeRemoteConfigEntry(stringValue: "active", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchValue(forKey: "status", type: .string) { updates in
            var iterator = updates.makeAsyncIterator()
            let first = try await iterator.next()
            #expect(try first?.get().value == ConfigValue(.string("active"), isSecret: false))
        }
    }

    @Test("watchValue activates before emission and ignores unrelated keys")
    func testWatchValueFilteringAndActivation() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "status": FakeRemoteConfigEntry(stringValue: "v1", source: .remote),
            "unrelated": FakeRemoteConfigEntry(stringValue: "u1", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchValue(forKey: "status", type: .string) { updates in
            var iterator = updates.makeAsyncIterator()
            let initial = try await iterator.next()
            #expect(try initial?.get().value == ConfigValue(.string("v1"), isSecret: false))

            // Emit unrelated update
            fake.setEntry(key: "unrelated", entry: FakeRemoteConfigEntry(stringValue: "u2", source: .remote))
            fake.yieldUpdate(updatedKeys: ["unrelated"])

            // Emit relevant update
            fake.setEntry(key: "status", entry: FakeRemoteConfigEntry(stringValue: "v2", source: .remote))
            fake.yieldUpdate(updatedKeys: ["status"])

            let second = try await iterator.next()
            #expect(try second?.get().value == ConfigValue(.string("v2"), isSecret: false))
            #expect(fake.activateCallCount >= 1)
        }
    }

    @Test("watchValue emits nil when key is removed")
    func testWatchValueRemovedKey() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "flag": FakeRemoteConfigEntry(stringValue: "true", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchValue(forKey: "flag", type: .bool) { updates in
            var iterator = updates.makeAsyncIterator()
            let initial = try await iterator.next()
            #expect(try initial?.get().value == ConfigValue(.bool(true), isSecret: false))

            fake.removeEntry(key: "flag")
            fake.yieldUpdate(updatedKeys: ["flag"])

            let second = try await iterator.next()
            #expect(try second?.get().value == nil)
        }
    }

    @Test("watchValue emits single failure on activation error and finishes")
    func testWatchValueActivationError() async throws {
        struct TestActivationError: Error, Equatable {}
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "flag": FakeRemoteConfigEntry(stringValue: "true", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchValue(forKey: "flag", type: .bool) { updates in
            var iterator = updates.makeAsyncIterator()
            let initial = try await iterator.next()
            #expect(try initial?.get().value == ConfigValue(.bool(true), isSecret: false))

            fake.setActivateError(TestActivationError())
            fake.yieldUpdate(updatedKeys: ["flag"])

            let second = try await iterator.next()
            guard case .failure(let error) = second else {
                Issue.record("Expected failure event")
                return
            }
            #expect(error is TestActivationError)

            let third = try await iterator.next()
            #expect(third == nil)
        }
    }

    @Test("watchValue emits single failure on stream error and finishes")
    func testWatchValueStreamError() async throws {
        struct TestStreamError: Error, Equatable {}
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "flag": FakeRemoteConfigEntry(stringValue: "true", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchValue(forKey: "flag", type: .bool) { updates in
            var iterator = updates.makeAsyncIterator()
            let initial = try await iterator.next()
            #expect(try initial?.get().value == ConfigValue(.bool(true), isSecret: false))

            fake.finishStream(throwing: TestStreamError())

            let second = try await iterator.next()
            guard case .failure(let error) = second else {
                Issue.record("Expected stream failure event")
                return
            }
            #expect(error is TestStreamError)

            let third = try await iterator.next()
            #expect(third == nil)
        }
    }

    @Test("watchValue emits single failure on conversion error during update and finishes")
    func testWatchValueConversionError() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "flag": FakeRemoteConfigEntry(stringValue: "true", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchValue(forKey: "flag", type: .bool) { updates in
            var iterator = updates.makeAsyncIterator()
            let initial = try await iterator.next()
            #expect(try initial?.get().value == ConfigValue(.bool(true), isSecret: false))

            fake.setEntry(key: "flag", entry: FakeRemoteConfigEntry(stringValue: "not-a-bool", source: .remote))
            fake.yieldUpdate(updatedKeys: ["flag"])

            let second = try await iterator.next()
            guard case .failure(let error) = second else {
                Issue.record("Expected conversion failure event")
                return
            }
            #expect(error as? FirebaseRemoteConfigProviderError == .invalidValue(key: "flag", requested: .bool))

            let third = try await iterator.next()
            #expect(third == nil)
        }
    }

    @Test("watchValue cleans up listener on cancellation")
    func testWatchValueCancellation() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "flag": FakeRemoteConfigEntry(stringValue: "true", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let task = Task {
            try await provider.watchValue(forKey: "flag", type: .bool) { updates in
                for await _ in updates {
                    if Task.isCancelled { break }
                }
            }
        }

        for _ in 0..<100 {
            if fake.isStreamActive { break }
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        #expect(fake.isStreamActive)
        task.cancel()
        _ = try? await task.value
        #expect(!fake.isStreamActive)
        #expect(fake.cancellationCount >= 1)
    }

    // MARK: - 9. Watch Snapshot

    @Test("watchSnapshot emits initial snapshot immediately and updates on changes")
    func testWatchSnapshotBasic() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "greeting": FakeRemoteConfigEntry(stringValue: "Hello", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        try await provider.watchSnapshot { updates in
            var iterator = updates.makeAsyncIterator()
            let initial = try await iterator.next()
            #expect(try initial?.value(forKey: "greeting", type: .string).value == ConfigValue(.string("Hello"), isSecret: false))

            fake.setEntry(key: "greeting", entry: FakeRemoteConfigEntry(stringValue: "World", source: .remote))
            fake.yieldUpdate(updatedKeys: ["greeting"])

            let second = try await iterator.next()
            #expect(try second?.value(forKey: "greeting", type: .string).value == ConfigValue(.string("World"), isSecret: false))
            #expect(fake.activateCallCount >= 1)
        }
    }

    @Test("watchSnapshot rethrows terminal activation error after drain")
    func testWatchSnapshotActivationErrorRethrow() async throws {
        struct TestActivationError: Error, Equatable {}
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "key": FakeRemoteConfigEntry(stringValue: "val", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        await #expect(throws: TestActivationError.self) {
            try await provider.watchSnapshot { updates in
                var snapshots: [any ConfigSnapshot] = []
                fake.setActivateError(TestActivationError())
                fake.yieldUpdate(updatedKeys: ["key"])
                for await snapshot in updates {
                    snapshots.append(snapshot)
                }
                #expect(snapshots.count == 1) // only initial snapshot emitted
            }
        }
    }

    @Test("watchSnapshot rethrows terminal stream error after drain")
    func testWatchSnapshotStreamErrorRethrow() async throws {
        struct TestStreamError: Error, Equatable {}
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "key": FakeRemoteConfigEntry(stringValue: "val", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        await #expect(throws: TestStreamError.self) {
            try await provider.watchSnapshot { updates in
                var snapshots: [any ConfigSnapshot] = []
                fake.finishStream(throwing: TestStreamError())
                for await snapshot in updates {
                    snapshots.append(snapshot)
                }
                #expect(snapshots.count == 1)
            }
        }
    }

    @Test("watchSnapshot handler error takes precedence over terminal error")
    func testWatchSnapshotHandlerErrorPrecedence() async throws {
        struct HandlerError: Error, Equatable {}
        struct TerminalStreamError: Error, Equatable {}
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "key": FakeRemoteConfigEntry(stringValue: "val", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        await #expect(throws: HandlerError.self) {
            try await provider.watchSnapshot { _ in
                fake.finishStream(throwing: TerminalStreamError())
                throw HandlerError()
            }
        }
    }

    @Test("watchSnapshot cleans up listener on cancellation")
    func testWatchSnapshotCancellation() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "flag": FakeRemoteConfigEntry(stringValue: "true", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        let task = Task {
            try await provider.watchSnapshot { updates in
                for await _ in updates {
                    if Task.isCancelled { break }
                }
            }
        }

        for _ in 0..<100 {
            if fake.isStreamActive { break }
            try await Task.sleep(nanoseconds: 1_000_000)
        }
        #expect(fake.isStreamActive)
        task.cancel()
        _ = try? await task.value
        #expect(!fake.isStreamActive)
        #expect(fake.cancellationCount >= 1)
    }

    @Test("watch methods unblock and terminate producer when handler exits early")
    func testWatchProducerTerminationOnHandlerReturn() async throws {
        let fake = FakeFirebaseRemoteConfigClient(entries: [
            "k": FakeRemoteConfigEntry(stringValue: "v", source: .remote)
        ])
        let provider = FirebaseRemoteConfigProvider(client: fake)

        // Exit immediately after consuming first element in watchValue
        try await provider.watchValue(forKey: "k", type: .string) { updates in
            var iter = updates.makeAsyncIterator()
            _ = try await iter.next()
        }
        #expect(!fake.isStreamActive)
        #expect(fake.cancellationCount >= 1)

        // Exit immediately after consuming first element in watchSnapshot
        try await provider.watchSnapshot { updates in
            var iter = updates.makeAsyncIterator()
            _ = try await iter.next()
        }
        #expect(!fake.isStreamActive)
        #expect(fake.cancellationCount >= 2)
    }

    // MARK: - 10. Core Compatibility Test Suite

    private func encodeStandardValue(_ value: ConfigValue) throws -> FakeRemoteConfigEntry {
        switch value.content {
        case .string(let str):
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: Double(str) ?? 0,
                dataValue: str.data(using: .utf8) ?? Data(),
                source: .remote
            )
        case .int(let intVal):
            let str = "\(intVal)"
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: Double(intVal),
                dataValue: str.data(using: .utf8) ?? Data(),
                source: .remote
            )
        case .double(let dblVal):
            let str = "\(dblVal)"
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: dblVal,
                dataValue: str.data(using: .utf8) ?? Data(),
                source: .remote
            )
        case .bool(let boolVal):
            let str = boolVal ? "true" : "false"
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: boolVal ? 1 : 0,
                dataValue: str.data(using: .utf8) ?? Data(),
                source: .remote
            )
        case .bytes(let bytes):
            let b64 = Data(bytes).base64EncodedString()
            return FakeRemoteConfigEntry(
                stringValue: b64,
                numberValue: 0,
                dataValue: b64.data(using: .utf8) ?? Data(),
                source: .remote
            )
        case .stringArray(let arr):
            let data = try JSONSerialization.data(withJSONObject: arr, options: [])
            let str = String(data: data, encoding: .utf8) ?? ""
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: 0,
                dataValue: data,
                source: .remote
            )
        case .intArray(let arr):
            let data = try JSONSerialization.data(withJSONObject: arr, options: [])
            let str = String(data: data, encoding: .utf8) ?? ""
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: 0,
                dataValue: data,
                source: .remote
            )
        case .doubleArray(let arr):
            let data = try JSONSerialization.data(withJSONObject: arr, options: [])
            let str = String(data: data, encoding: .utf8) ?? ""
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: 0,
                dataValue: data,
                source: .remote
            )
        case .boolArray(let arr):
            let data = try JSONSerialization.data(withJSONObject: arr, options: [])
            let str = String(data: data, encoding: .utf8) ?? ""
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: 0,
                dataValue: data,
                source: .remote
            )
        case .byteChunkArray(let chunks):
            let b64Strings = chunks.map { Data($0).base64EncodedString() }
            let data = try JSONSerialization.data(withJSONObject: b64Strings, options: [])
            let str = String(data: data, encoding: .utf8) ?? ""
            return FakeRemoteConfigEntry(
                stringValue: str,
                numberValue: 0,
                dataValue: data,
                source: .remote
            )
        }
    }

    @Test("Provider passes the full core ProviderCompatibilityTest suite")
    func testProviderCompatibilitySuite() async throws {
        #expect(ProviderCompatibilityTest.standardValues.count == 20)

        var entries: [String: FakeRemoteConfigEntry] = [:]
        for (key, value) in ProviderCompatibilityTest.standardValues {
            let encodedKey = key.components.joined(separator: ".")
            entries[encodedKey] = try encodeStandardValue(value)
        }

        let fakeClient = FakeFirebaseRemoteConfigClient(entries: entries)
        let provider = FirebaseRemoteConfigProvider(client: fakeClient)

        try await ProviderCompatibilityTest(provider: provider).run()
    }
}
