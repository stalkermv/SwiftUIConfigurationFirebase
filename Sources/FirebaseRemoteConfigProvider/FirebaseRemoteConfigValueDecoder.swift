//
//  FirebaseRemoteConfigValueDecoder.swift
//  FirebaseRemoteConfigProvider
//

import Foundation
import CoreFoundation
import SwiftUIConfiguration

enum FirebaseRemoteConfigValueDecoder {
    static func validateKey(_ key: AbsoluteConfigKey) throws -> String {
        guard !key.components.isEmpty else {
            throw FirebaseRemoteConfigProviderError.emptyKey
        }
        let encodedKey = key.components.joined(separator: ".")
        guard key.context.isEmpty else {
            throw FirebaseRemoteConfigProviderError.unsupportedContext(key: encodedKey)
        }
        return encodedKey
    }

    static func decode(
        key: String,
        raw: FirebaseRemoteConfigRawValue?,
        requestedType: ConfigType
    ) throws -> LookupResult {
        guard let raw else {
            return LookupResult(encodedKey: key, value: nil)
        }

        switch requestedType {
        case .string:
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.string(raw.stringValue), isSecret: false)
            )

        case .bool:
            let lower = raw.stringValue.lowercased()
            if lower == "true" {
                return LookupResult(
                    encodedKey: key,
                    value: ConfigValue(.bool(true), isSecret: false)
                )
            } else if lower == "false" {
                return LookupResult(
                    encodedKey: key,
                    value: ConfigValue(.bool(false), isSecret: false)
                )
            } else {
                throw FirebaseRemoteConfigProviderError.invalidValue(key: key, requested: .bool)
            }

        case .int:
            let val = raw.numberValue
            guard val.isFinite,
                  val.rounded(.towardZero) == val,
                  Double(Int.min) <= val,
                  val < -Double(Int.min) else {
                throw FirebaseRemoteConfigProviderError.invalidValue(key: key, requested: .int)
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.int(Int(val)), isSecret: false)
            )

        case .double:
            let val = raw.numberValue
            guard val.isFinite else {
                throw FirebaseRemoteConfigProviderError.invalidValue(key: key, requested: .double)
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.double(val), isSecret: false)
            )

        case .bytes:
            guard let data = Data(base64Encoded: raw.stringValue) else {
                throw FirebaseRemoteConfigProviderError.invalidBase64(key: key)
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.bytes(Array(data)), isSecret: false)
            )

        case .stringArray:
            guard let jsonObject = try? JSONSerialization.jsonObject(with: raw.dataValue, options: []),
                  let array = jsonObject as? [String] else {
                throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .stringArray)
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.stringArray(array), isSecret: false)
            )

        case .intArray:
            guard let jsonObject = try? JSONSerialization.jsonObject(with: raw.dataValue, options: []),
                  let array = jsonObject as? [Any] else {
                throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .intArray)
            }
            var intValues: [Int] = []
            intValues.reserveCapacity(array.count)
            for element in array {
                guard let num = element as? NSNumber,
                      CFGetTypeID(num as CFTypeRef) != CFBooleanGetTypeID() else {
                    throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .intArray)
                }
                let val = num.doubleValue
                guard val.isFinite,
                      val.rounded(.towardZero) == val,
                      Double(Int.min) <= val,
                      val < -Double(Int.min) else {
                    throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .intArray)
                }
                intValues.append(Int(val))
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.intArray(intValues), isSecret: false)
            )

        case .doubleArray:
            guard let jsonObject = try? JSONSerialization.jsonObject(with: raw.dataValue, options: []),
                  let array = jsonObject as? [Any] else {
                throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .doubleArray)
            }
            var doubleValues: [Double] = []
            doubleValues.reserveCapacity(array.count)
            for element in array {
                guard let num = element as? NSNumber,
                      CFGetTypeID(num as CFTypeRef) != CFBooleanGetTypeID() else {
                    throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .doubleArray)
                }
                let val = num.doubleValue
                guard val.isFinite else {
                    throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .doubleArray)
                }
                doubleValues.append(val)
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.doubleArray(doubleValues), isSecret: false)
            )

        case .boolArray:
            guard let jsonObject = try? JSONSerialization.jsonObject(with: raw.dataValue, options: []),
                  let array = jsonObject as? [Any] else {
                throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .boolArray)
            }
            var boolValues: [Bool] = []
            boolValues.reserveCapacity(array.count)
            for element in array {
                guard let num = element as? NSNumber,
                      CFGetTypeID(num as CFTypeRef) == CFBooleanGetTypeID() else {
                    throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .boolArray)
                }
                boolValues.append(num.boolValue)
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.boolArray(boolValues), isSecret: false)
            )

        case .byteChunkArray:
            guard let jsonObject = try? JSONSerialization.jsonObject(with: raw.dataValue, options: []),
                  let array = jsonObject as? [String] else {
                throw FirebaseRemoteConfigProviderError.invalidJSON(key: key, requested: .byteChunkArray)
            }
            var chunks: [[UInt8]] = []
            chunks.reserveCapacity(array.count)
            for stringElement in array {
                guard let data = Data(base64Encoded: stringElement) else {
                    throw FirebaseRemoteConfigProviderError.invalidBase64(key: key)
                }
                chunks.append(Array(data))
            }
            return LookupResult(
                encodedKey: key,
                value: ConfigValue(.byteChunkArray(chunks), isSecret: false)
            )
        }
    }
}
