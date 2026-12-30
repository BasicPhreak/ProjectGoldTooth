# Project Gold Tooth

Modular World of Warcraft: Forever addon suite for automating banker transfers, guild tithes, and character gold tracking.

## Version
**v2.2.8**

## Modules
- **GoldTooth** — Core engine, SavedVariables (`GoldToothDB`), persistent window positioning, Mailbox tab, Statistics window, and minimap button.
- **GoldTooth_GoldToBanker** — Excess gold transfer button on Send Mail with reserve gold and postage calculation.
- **GoldTooth_GuildTithe** — Configurable percentage tithe tracking with a pending Guild Bank deposit popup.
- **GoldTooth_GoldRecord** — Active-character income/expense ledger (1h, 24h, 7d, 30d, All Time), draggable mini window, Shift+5s hold Clear Log button, and History date-range search (`2026–2027`, floor `12/29/2026`).

## Slash Commands
- `/goldtooth` — Toggle main window
- `/goldtooth stats` — Toggle Statistics window
- `/goldtooth tithe` — Open Guild Tithe Deposit popup
- `/goldtooth banker` — Trigger Gold to Banker (at Mailbox)
- `/goldtooth record` (or `/goldrecord`, `/gr`) — Toggle Gold Record window
- `/goldrecord history` — Toggle History window
- `/goldtooth help` — Print command list

## Installation
Extract the four folders (`GoldTooth`, `GoldTooth_GoldToBanker`, `GoldTooth_GuildTithe`, `GoldTooth_GoldRecord`) into:
`Interface/AddOns/`
Then restart the client or run `/reload`.

## SavedVariables
- `GoldToothDB` — Banker settings, tithe percentage/pending copper, rolling stats, minimap button state, and window positions (`Main`, `Stats`, `GuildTithePopup`).
- `GoldTooth_GoldRecordDB` — Transaction log and Gold Record / Mini / History window positions.

## Versioning Rules
- **1st digit:** Major UI changes
- **2nd digit:** Minor UI changes
- **3rd digit:** Code or text updates
