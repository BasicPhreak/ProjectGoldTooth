# Changelog

All notable changes to **Gold Tooth Suite** (WoW: Forever — `Interface: 16001`) are documented in this file.

## [2.6.6] - 2027-01-02

### Added
- **Data Compatibility Helpers (`GoldTooth/GoldTooth_DataCompat.lua`):** Added a lightweight compatibility layer loaded ahead of `Core.lua` to keep historical `SavedVariables` safe and consistent across updates.
  - Added `GoldTooth.Events.GetTimestamp(entry)` for safe event timestamp reads (`ts` with fallback to legacy `t`).
  - Added `GoldTooth.Events.MigrateTimestamps(db, stripLegacyKey)` to copy legacy `t` timestamps to `ts` non-destructively on load during transition.
  - Added `GoldTooth.Events.Append(db, kind, amount, ts)` to standardize new event rows on `ts`.
  - Added `GoldTooth.NormalizeCharKey`, `GoldTooth.FormatCharDisplay`, and `GoldTooth.CharKeysMatch` to safely handle character keys with empty or missing realm suffixes (e.g., `Leeroy-`, `Mankrik-`).
- **Debug Log Test Build / Staging Skeleton:** Included `Staging.lua` (gated off by default via `enabled = false`, `schemaVersion = 1`, `maxEntries = 250`) and `/goldtooth log` for session diagnostics.
- **Documentation & Licensing:** Added `README.md` (installation layout and `/goldtooth` slash commands) and updated `LICENSE` (MIT License — Copyright (c) 2006 - 2007 Clayton Quinnell (Basic Phreak)).

### Fixed
- **Event Timestamp Key Drift (`Core.lua`):** Updated `GetStats()` and `ClearStats()` to read timestamps through `GoldTooth.Events.GetTimestamp(e)` (with fallback to `e.ts or e.t or 0`) and triggered a non-destructive `MigrateTimestamps(db, false)` pass on `ADDON_LOADED`.
- **Trailing-Hyphen Character Keys (`GoldRecord.lua`):** Updated period and date-range filters to match character keys via `GoldTooth.CharKeysMatch(e.char, playerKey)` so records with empty realm suffixes continue to match and filter reliably.

### Changed
- **SavedVariables Forward Compatibility:** Preserved all existing `GoldToothDB` and `GoldTooth_GoldRecordDB` historical gold data intact—no destructive rewrites or resets. Legacy `t` keys remain alongside `ts` during soak testing.
- **Module Load Order (`GoldTooth.toc`):** Loaded `GoldTooth_DataCompat.lua` before `Core.lua` and updated `.toc` metadata for `v2.6.6`.
