# AutoQuestTargetMacro

A lightweight **World of Warcraft: Forever** (`Interface: 16001`) addon that displays a dynamic action bar with 3D portraits of nearby quest mobs — inspired by RestedXP's targeting frame, without requiring a static quest database.

> **Built with [Google Antigravity](https://antigravity.google) (Free Tier).**

---

## Features

- **Automatic Quest Mob Discovery:** Scans unit tooltips and compares against your active quest log whenever mobs appear on nameplates, mouseover, your target, or party targets.
- **3D Portrait Action Bar:** Renders clickable `SecureActionButtonTemplate` buttons with live `PlayerModel` portraits and active target highlighting.
- **One-Click Target, Ping & Raid Marker:**
  - Left-clicking a button clears your current target and runs `/targetexact <MobName>`.
  - Optionally sends a `/ping` on living hostile targets (when pings are enabled in-game).
  - Optionally applies an unused raid target marker (`/tm`) on living hostile targets, skipping marks already used on nearby units and avoiding re-marking targets that already have a marker.
  - Right-clicking a button manually dismisses that mob from the bar.
- **Smart Auto-Cleanup:**
  - Removes mobs automatically as soon as the associated quest or objective is completed.
  - Hides mobs after a configurable timeout (default: `60s`) when no longer seen nearby, and re-adds them automatically if spotted again while still needed.
- **Nearby-Mob Test Mode:** `/aqtm test` grabs up to 2 living nearby NPCs/mobs (or dummy placeholders if none are around) so you can position and test the bar anywhere.
- **Bilingual Settings UI:** Supports **English** and **Deutsch** (auto-detected from client locale or switchable live in Options → AddOns → `AutoQuestTargetMacro`).

---

## Installation

1. Copy the `AutoQuestTargetMacro` folder into your *WoW: Forever* AddOns directory:
   ```text
   World of Warcraft\_forever_\Interface\AddOns\AutoQuestTargetMacro
   ```
2. Make sure enemy **Nameplates** are enabled in-game so nearby quest mobs are detected automatically.

---

## Slash Commands

| Command | Action |
|---|---|
| `/aqtm` | Open the Settings panel |
| `/aqtm test` | Toggle Test Mode (adds up to 2 nearby mobs) |
| `/aqtm lock` / `/aqtm unlock` | Lock or unlock bar dragging |
| `/aqtm ping` | Toggle ping-on-click on or off |
| `/aqtm reset` | Reset bar position to default |
| `/aqtm debug` | Toggle debug chat output |
| `/aqtm apicheck` | Print client API availability check |

---

## Notes & Limitations

- Due to Blizzard's combat lockdown (`InCombatLockdown()`), adding/removing buttons or updating secure macro attributes happens out of combat (updates triggered during combat are queued and applied as soon as combat ends).
- Pings only work when the Ping System is enabled in WoW's game options.
