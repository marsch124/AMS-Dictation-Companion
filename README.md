# AMS Dictation Companion

You speak; tidy text comes out. iPhone, iPad and Mac. Everything runs on the device with Apple's own listening
and Apple's on-device writing help; nothing is sent to the internet and the voice recording is never kept.

## Build
- `xcodegen generate` makes `AMSDictationCompanion.xcodeproj` from `project.yml`.
- Open it and build the scheme `AMSDictationCompanion` (iPhone, iPad or Mac).
- Rule tests: `swift test --package-path Core`.
- The written specification is in `Docs/SPEC.md`.

## Nothing real in this repository
No keys, ids, paths or personal data. `Tools/release.sh` takes its three private values from the environment.
All examples and sample data are invented.
