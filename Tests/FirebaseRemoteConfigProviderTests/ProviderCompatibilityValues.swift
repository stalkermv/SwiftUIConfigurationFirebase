//
//  ProviderCompatibilityValues.swift
//  FirebaseRemoteConfigProviderTests
//

import Configuration

/// The values upstream `ProviderCompatTest` expects the provider under test to hold.
///
/// `ConfigurationTesting` documents this data set but does not export it.
enum ProviderCompatibilityValues {
    static let standard: [AbsoluteConfigKey: ConfigValue] = {
        let magic: [UInt8] = [0x6d, 0x61, 0x67, 0x69, 0x63]
        let magic2: [UInt8] = [0x6d, 0x61, 0x67, 0x69, 0x63, 0x32]

        let contents: [String: ConfigContent] = [
            "string": .string("Hello"),
            "other.string": .string("Other Hello"),
            "int": .int(42),
            "other.int": .int(24),
            "double": .double(3.14),
            "other.double": .double(2.72),
            "bool": .bool(true),
            "other.bool": .bool(false),
            "bytes": .bytes(magic),
            "other.bytes": .bytes(magic2),
            "stringy.array": .stringArray(["Hello", "World"]),
            "other.stringy.array": .stringArray(["Hello", "Swift"]),
            "inty.array": .intArray([42, 24]),
            "other.inty.array": .intArray([16, 32]),
            "doubly.array": .doubleArray([3.14, 2.72]),
            "other.doubly.array": .doubleArray([0.9, 1.8]),
            "booly.array": .boolArray([true, false]),
            "other.booly.array": .boolArray([false, true, true]),
            "byteChunky.array": .byteChunkArray([magic, magic2]),
            "other.byteChunky.array": .byteChunkArray([magic, magic2, magic]),
        ]

        return Dictionary(
            uniqueKeysWithValues: contents.map { key, content in
                (AbsoluteConfigKey(ConfigKey(key)), ConfigValue(content, isSecret: false))
            }
        )
    }()
}
