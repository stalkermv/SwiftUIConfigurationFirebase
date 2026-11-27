# Security Policy

## Reporting Security Issues

Please do not report security issues in public issues. Use
[GitHub Security Advisories](https://github.com/stalkermv/SwiftUIConfigurationFirebase/security/advisories/new) instead.
I usually respond within a few days.

## Scope

Firebase Remote Config is not a secret store: every parameter can be read by anyone who has the app.
The provider never marks values as secret.

## Dependencies

This package builds on [SwiftUIConfiguration](https://github.com/stalkermv/SwiftUIConfiguration),
Apple's [swift-configuration](https://github.com/apple/swift-configuration) and Firebase Remote Config. Check their
security policies too.
