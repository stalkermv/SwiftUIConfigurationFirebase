# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- `FirebaseRemoteConfigProvider`, a `ConfigProvider` backed by Firebase Remote Config through the
  `FirebaseRemoteConfigClient` protocol, so the package itself does not depend on Firebase.
- Typed reads for scalars, base64 bytes and JSON arrays, with strict validation.
- `fetchValue` and `fetchAndActivate()` that activate fetched values before reading them.
- `watchValue` and `watchSnapshot` driven by real-time Remote Config updates.
- Immutable snapshots.
- Support for iOS 18, macOS 15, tvOS 18, watchOS 11 and visionOS 2.
