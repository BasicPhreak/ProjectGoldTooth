# Gold Tooth Suite (WoW: Forever — v2.6.6)

Modular gold management suite for **World of Warcraft: Forever** (`Interface: 16001`).

## Included Addons
* **GoldTooth** — Core engine, shared `GoldToothDB` SavedVariables, statistics, UI, minimap button, and `GoldTooth_DataCompat.lua` compatibility helpers.
* **GoldTooth_GoldToBanker** — Automatically mails excess gold above your reserve floor (factoring in postage) to your banker alt.
* **GoldTooth_GuildTithe** — Tracks income and helps deposit a configurable percentage into the guild bank.
* **GoldTooth_GoldRecord** — Tracks all gold income and expenses across 1h, 24h, 7d, 30d, All-Time, and History views.

## Installation
Extract the four folders directly into your WoW: Forever AddOns directory:
```text
World of Warcraft/_forever_/Interface/AddOns/
├── GoldTooth/
├── GoldTooth_GoldToBanker/
├── GoldTooth_GuildTithe/
└── GoldTooth_GoldRecord/
```

## Slash Commands
* `/goldtooth` — Toggle main window
* `/goldtooth stats` — Toggle Statistics window
* `/goldtooth tithe` — Open Guild Tithe Deposit popup
* `/goldtooth banker` — Trigger Gold to Banker (at a mailbox)
* `/goldtooth goldrecord` (or `/goldtooth record`) — Toggle Gold Record
* `/goldtooth log` — View the session debug log
* `/goldtooth help` — List available commands

## License
MIT License — see `LICENSE`.
