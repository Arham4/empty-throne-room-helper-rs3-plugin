<p align="center">
  <img src="modio_listing.png" alt="Empty Throne Room Helper" width="640">
</p>

# Empty Throne Room Helper

A lightweight RuneScape 3 Client Plugin (Lua 5.4.8) that assists players skilling inside **The Empty Throne Room**.

## Screenshots

| Agility — Manual Auto-cycles | Divination — Senntisten Crystals |
| :---: | :---: |
| ![Agility Showcase](modio_gallery/1_agility_showcase.png) | ![Divination Showcase](modio_gallery/2_divination_showcase.png) |

<p align="center">
  <img src="modio_gallery/3_hud_overview.png" alt="Empty Throne Room Helper HUD Overview" width="760">
</p>

## Features

- **Agility (Manual Auto-cycles):**
  - Highlights the empowered bike in 3D world space (tile outline + elevated beacon) — cyan when targeting, green while riding the empowered bike, and red warning if riding a non-empowered bike.
  - Plays a single chime (`alert_switch.ogg`) when empowerment rotates while you are in the Agility area.
  - Tracks live XP/hr, session XP, ETA, and exact 800,000 XP cap progress from `VarPlayer.FOTG2_DIGSITE_VARP1`.
- **Divination (Senntisten Crystals):**
  - Displays the active empowered crystal colour (`Red`, `Blue`, `Green`, `Yellow`) and backpack crystal counts (`Raw`, `R`, `B`, `G`, `Y`) in the HUD.
  - Highlights the currently empowered crate with a full-tile outline + elevated beacon, and marks any other crates matching coloured crystals in your inventory with a distinct ground-only diamond.
  - Tracks live XP/hr, ETA, and exact 800,000 XP cap progress from `VarPlayer.FOTG2_DIGSITE_VARP2`.
- **Draggable HUD & Settings Panel:**
  - Automatically appears inside The Empty Throne Room and cleans up all HUD and 3D overlays immediately on exit.
  - Configurable in Plugin Hub Settings (master sound toggle, per-event toggles, volume, cooldown, idle threshold, overlay depth mode, and HUD preview toggle).

## Compliance & Privacy

This plugin provides overlays, audio alerts, and XP tracking only—it performs **no** gameplay automation, input simulation, hidden-state prediction, or external network requests (`httpAccess` is not requested).

## Permissions

No permissions are required (`requiredPermissions: []`). Optional permissions:

- `chatAccess`: Reads local system chat inside The Empty Throne Room for 800,000 XP cap notices.
- `trackingAccess`: Scopes local cap completion and fallback progress in `PersistentDB` per character (`Player.GetTrackingID()`).

## Development & Beta Testing

1. Copy `plugin.json`, `main.lua`, `resources/`, and `src/` into your Beta `dev_plugins` folder:
   ```text
   C:\ProgramData\Jagex\RuneScape-BETA\dev_plugins\empty-throne-room\
   ```
2. Open the RuneScape Beta developer console (`Alt + ``) and run:
   ```text
   prf
   plist
   pon empty-throne-room
   ```
3. Use `prl empty-throne-room` to hot-reload after edits and `poff empty-throne-room` to disable.
4. When packaging a release zip for mod.io, include only `plugin.json`, `main.lua`, `resources/`, and `src/` directly at the top level of the zip (exclude `.git`, `.gitignore`, `.agents/`, `README.md`, `MODIO_DESCRIPTION.md`, `modio_listing.png`, and `modio_gallery/`).

## Project Structure

- `plugin.json` — Plugin manifest, permissions, and settings icon flag
- `main.lua` — Lifecycle entrypoint (`Event.Logic`, `Event.VarTransmit`, `Event.ChatMessage`, `PluginShutdown`)
- `src/constants.lua` — Verified Empty Throne Room bounds, loc/obj/var IDs, palettes, and defaults
- `src/state.lua` — Reactive state store, pub/sub bus, and rolling-window XP/hr + ETA metrics
- `src/storage.lua` — Typed `PersistentDB` persistence wrapper
- `src/zone.lua` — `CoordGrid` bounds and sub-area detection
- `src/detectors.lua` — Agility, Divination, VarPlayer, and chat detectors
- `src/world_overlay.lua` — 3D `ShapeData` / `ShapeEntity` tile, diamond, and beacon overlays
- `src/hud.lua` — Draggable `TOPLEVEL_V2` HUD overlay
- `src/alerts.lua` — Skill-scoped `.ogg` audio alert controller with cooldowns
- `src/settings.lua` — `Event.SettingsLayerReady` configuration panel
- `resources/` — Bundled `ribbon.png`, `alert_switch.ogg`, and `alert_idle.ogg`
