# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [1.5.1] - 2026-12-31

### Fixed
- Updating from Box Office Mojo works with the site's new page layout. It had found no
  totals for newer films, and only the original release's for re-released ones
- One film that can't be read, or a year with fewer than 200 films, no longer stops the
  whole update. Films are saved as they arrive and fetched four at a time, with one
  request each instead of two

## [1.5.0] - 2026-12-31

### Added
- Quiz statistics, opened from the quiz: day streak, totals, accuracy by kind of quiz,
  and mastery by award
- Quiz questions on Oscar records: who has the most nominations or wins overall, for
  acting, and for each acting and directing award, and how many they have

### Fixed
- Oscar Statistics, the nominations dialog and the person lookup now count nominations
  the same way as the quiz. Shared nominations count for each person, and unofficial
  nominations no longer count. Overall totals also leave out sci-tech awards, and the
  statistics rank people only, not studios or unknown nominees

## [1.4.0] - 2026-12-31

### Added
- Oscar Quiz, built on the shared `quiz_core` package: questions on who won, for which
  film and at which ceremony, with hints, an optional timer, a daily five, and mastery
  kept for every award. Answers and results are saved in ObjectBox
- Box Office List screen: browse and sort films by year or decade
- Settings can update box office figures from Box Office Mojo for a chosen number of
  years

### Changed
- Upgraded ObjectBox from 5.3.2 to 6.0.0-rc.2 and switched `objectbox_flutter_libs`
  from the vendored copy in `third_party/` back to the published package
- Raised the macOS deployment target from 11.0 to 12.0, as ObjectBox 6 requires
- Android builds now use Gradle 9.5.0 and Android Gradle Plugin 9.1.1, as Flutter 3.50
  requires
- Refreshed the bundled box office data (as of 2026-05-23)
- Migrated iOS and macOS from CocoaPods to Swift Package Manager

### Fixed
- Unreadable option chips in the light theme in the Box Office Mojo update dialog

## [1.3.1] - 2026-03-20

### Changed
- Reduced spacing throughout the Nominee Lookup screen
- Renamed "Nominee Lookup" hint text on main page to "Movie Lookup"

### Removed
- "Nominee ID Lookup" entry from the app drawer

## [1.3.0] - 2026-03-16

### Added
- `update_data.py` master data-update script: scrape box office for a new year,
  merge all `boxoffice_YYYY.csv` files into `assets/data/all_boxoffice.csv`,
  optionally replace `oscar_nominee.csv`, and stamp `assets/data/data_info.json`
  with the current date and Academy Awards ceremony number
- `assets/data/data_info.json` — bundled data freshness metadata (`dataUpdatedAt`,
  `lastCeremony`, `generatedAt`) stamped by the update script
- Settings screen **Data Information** section showing:
  - *CSV data as of* — date the bundled data was last updated (from `data_info.json`)
  - *Database loaded* — date/time the device's local ObjectBox DB was last
    populated from CSV (stored in SharedPreferences)
- `BoxOfficeService.getDbLoadedAt()` — static helper returning the SharedPreferences
  `db_loaded_at` timestamp written after every successful CSV import

### Fixed
- Android `versionCode` and `versionName` were hardcoded to `1` / `"1.0"` in
  `build.gradle.kts`, causing `INSTALL_FAILED_VERSION_DOWNGRADE` on every reinstall.
  Both now use `flutter.versionCode` / `flutter.versionName` so they track
  `pubspec.yaml` automatically.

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
