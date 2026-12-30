# Changelog — Project Gold Tooth

## v2.2.8 (2026-12-29)
- Humanized programmer comments across all 6 Lua files (with a slight touch of sarcasm).
- Added `README.md` and `CHANGELOG.md` for release packaging.
- Completed release audit: all `.toc` versions, `GT.version`, and Lua quote/newline checks passed.

## v2.2.7 (2026-12-29)
- Added persistent window position saving/restoring via `GoldToothDB.windowPositions` for `GoldToothMainFrame`, `GoldToothStatsFrame`, and `GoldToothGuildTithePopup`.
- Passed default coordinates directly into `CreateWowWindow()` so saved positions are never overwritten on open.

## v2.2.6 (2026-12-29)
- Fixed syntax error (literal newline inside string) in `GoldTooth_GuildTithe/GuildTithe.lua` that prevented the Guild Tithe module from loading.
- Restored Guild Tithe section rendering in the main window and `/goldtooth tithe` popup.

## v2.2.5 and earlier
- Built modular 4-folder architecture (`GoldTooth`, `GoldTooth_GoldToBanker`, `GoldTooth_GuildTithe`, `GoldTooth_GoldRecord`).
- Added 128x128 32-bit TGA minimap icon with left-drag orbit and right-drag free placement.
- Added Gold Record tracking (1h, 24h, 7d, month, all-time), Shift+5s hold Clear Log, draggable mini ticker window, and History date-range search (`12/29/2026` floor, `2026–2027`).
