# Gold Tooth Suite

**Gold Tooth** is a modular gold-management suite for **World of Warcraft: Forever** built for clean automation and hard numbers on where every copper goes. It ships as a lightweight core with three toggleable submodules—enable all three for the full suite, or turn individual modules off right from your AddOns menu.

![Version](https://img.shields.io/badge/version-2.6.4-ffd100)
![Interface](https://img.shields.io/badge/interface-16001-blue)
![License](https://img.shields.io/badge/license-MIT-green)

---

## Features

### Core (`GoldTooth`)
* **Unified Main Window:** Central hub for enabled submodules with persistent window-position memory.
* **Statistics Window:** Side-by-side breakdown cards for **Last Day (24h)**, **Last Week (7d)**, **Last Month (30d)**, and **All Time (Permanent)** showing Gold to Banker, Guild Tithe, and combined totals. Includes a **5-second hold safeguard** before clearing All Time stats.
* **Mailbox Tab Integration:** Adds a **Gold Tooth** tab directly onto the Mailbox frame for quick access while sorting mail.
* **Blizzard Settings Panel:** Integrated entry in the standard AddOns settings menu.
* **Custom Minimap Button:**
  * **Left-click:** Toggle the main window.
  * **Left-drag:** Orbit around the minimap ring.
  * **Right-drag:** Place freely anywhere on screen.
  * Toggle visibility anytime from the main window.

### Submodules
* **`GoldTooth_GoldToBanker` — Gold to Banker**
  * Automatically mails excess gold above your chosen reserve (factoring in postage) to your banker alt (supports First Name + optional Last Name).
  * Displays your character's **Total Sent to Banker** right in the main window and includes that cumulative all-time figure in the mail body.
* **`GoldTooth_GuildTithe` — Guild Tithe**
  * Tracks a configurable percentage (**0%–100%**) of incoming gold owed to your guild bank.
  * **Deposit Tithe Options Window:** Includes a **Master Tithe** slider, a **Lock All Sliders to Master** toggle, and independent per-source sliders for *Loot / Quest / Misc*, *Vendor Sales*, *Auction House*, *Mail Received*, and *Player Trade*.
  * **Guild Bank Popup:** Automatically pops up when you open the Guild Bank with a pending tithe balance so you can submit, toggle options, or cancel in one click.
* **`GoldTooth_GoldRecord` — Gold Record**
  * Character-only income, expense, and net gold ledger across **Last Hour**, **Last 24h**, **Last 7d**, **Last Month**, and **All Time**, complete with a source-by-source breakdown.
  * **Draggable Mini Window:** Floating G/S/C ticker mirroring your currently selected period. Left-click to toggle the full Gold Record menu; left-drag to reposition.
  * **History Search Window:** Query any specific date (`2026-12-29` through `2027-12-31`) via labeled Month / Date / Year dropdowns to inspect entry count, income, expenses, net total, and top sources.
  * **Clear Log Safeguard:** Requires **Shift + Left-Click (hold 5 seconds)** to prevent accidental wipes.

---

## Slash Commands (`/goldtooth`)

All commands use `/goldtooth` (no `/gt` alias, to avoid conflicts with other addons):

| Command | Description |
| :--- | :--- |
| `/goldtooth` | Toggle the main window |
| `/goldtooth stats` | Toggle the Statistics window |
| `/goldtooth tithe` | Open the Guild Tithe Deposit popup |
| `/goldtooth banker` | Trigger Gold to Banker (requires a Mailbox open) |
| `/goldtooth record` or `/goldtooth goldrecord` | Toggle the Gold Record window |
| `/goldtooth history` | Toggle the Gold Record History search window |
| `/goldtooth resetpos` | Reset all saved window positions to defaults |
| `/goldtooth help` | Print the command list in chat |

---

## Installation

1. Download the latest release zip (`GoldToothSuite_v2.6.4_FINAL.zip`).
2. Extract all **4 folders** into your `Interface/AddOns/` directory:
   * `GoldTooth` *(required core)*
   * `GoldTooth_GoldToBanker`
   * `GoldTooth_GuildTithe`
   * `GoldTooth_GoldRecord`
3. Restart the game or run `/reload`.
4. Enable or disable individual submodules from the **AddOns** menu at any time.

---

## Changelog

### `v2.6.4` (Final `2.x.x` Release)
* **Guild Tithe Popup:** Clicking **Options** while *Deposit Tithe Options* is already open now properly toggles it closed/open instead of dismissing the deposit popup.

### `v2.6.3`
* Code readability and cleanup pass: removed unnecessary defensive guards on standard WoW APIs, added `ClampPct()` helper in `GuildTithe.lua`, replaced em-dashes with standard hyphens, and removed unused `SafeTrim` helper in `GoldRecord.lua`.

### `v2.6.2`
* Fixed unescaped backslashes in `SetBackdrop` texture paths (`UI.lua`, `GuildTithe.lua`, `GoldRecord.lua`).
* Aligned `GoldToothGuildTithePopup` frame strata to `DIALOG` with `Raise()` hooks so it layers cleanly with other windows.
* Added `lastMoney = nil` startup guard in `GoldRecord.lua` to prevent login money events from logging wallet balance as income.
* Added duplicate checks before inserting into `UISpecialFrames` and merged redundant `OnHide` hooks.

---

## Planned (`v3.0.0`)
* Unified single-window tabbed UI consolidating **Overview**, **Tithe Options**, **Statistics**, **Gold Record**, and **History** into one frame (while keeping the **Deposit Tithe** popup and **Gold Record Mini Window** standalone).

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.  
Copyright © 2026 Clayton Quinnell.