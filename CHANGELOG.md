# Changelog

All notable changes to this project will be documented in this file.

## [1.2.1] - 2026-02-09

### Changed
- Updated nominee data for 2025 awards

## [1.2.0] - 2026-01-23

### Changed
- Upgraded to Riverpod 3.x API
  - Replaced `StateNotifier` with `Notifier` pattern
  - Converted all `StateProvider` instances to `NotifierProvider`
  - Updated all state management code with proper setter methods
- Updated iOS deployment target from 13.0 to 15.0 for ObjectBox 5.1.1 compatibility
- Updated macOS deployment target from 10.15 to 11.0 for ObjectBox 5.1.1 compatibility
- Updated CocoaPods dependencies for both iOS and macOS
- Changed ObjectBox storage location to use Application Support directory for better sandbox compatibility

### Fixed
- Fixed all Riverpod 3.x compatibility issues
- Fixed ObjectBox storage permission errors on macOS by disabling sandbox in debug mode
- Fixed syntax error in ObjectBox package cache
- Fixed unused variable warning in test files

### Technical
- ObjectBox updated to 5.1.1
- Build runner regenerated code for latest ObjectBox version
- Cleaned and rebuilt project dependencies

## [1.1.0] - Previous Version

Previous changes not documented.
