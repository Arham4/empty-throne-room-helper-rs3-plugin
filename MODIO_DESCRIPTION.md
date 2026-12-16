# Empty Throne Room Helper — Mod.io Listing Description

> Rich HTML version for Mod.io's TinyMCE editor is generated in your scratch folder (`modio_description.html`). Keep the **Summary** below for the Mod.io Summary field.

## Mod.io Listing Metadata (Do Not Paste Into Description Body)

- **Plugin name (1–50 ASCII chars, matches `plugin.json` `name`):**
  `Empty Throne Room Helper`
- **Summary (10–150 ASCII chars; do not repeat name or start with "This plugin..."):**
  `3D highlights, audio alerts, XP/hr, and 800k cap tracking for Agility bikes and Divination crystals in the Empty Throne Room.`
- **Plugin listing image:** `modio_listing.png` (`640x360`, 16:9 PNG)
- **Tags:** `Skilling`, `Interface`, `Utility`, `Stats and Analytics`, `Notification and Timers`, `Content helpers`, `chatAccess (optional)`, `trackingAccess (optional)`
- **Platforms:** Windows, Mac, Linux (exclude Source)
- **Zip package (`empty-throne-room-1-0-0.zip`):** Place `plugin.json`, `main.lua`, `resources/`, and `src/` directly at the top level of the zip.

---

#### Empty Throne Room Helper

- Automatically detects when you enter The Empty Throne Room and hides all overlays and the HUD cleanly when you leave.
- Highlights the currently empowered Manual Auto-cycle in 3D world space with a ground tile outline and elevated beacon (cyan before hopping on, green while riding the empowered bike, and red if riding a non-empowered bike).
- Displays the currently empowered Senntisten crystal colour in the HUD and highlights the matching deposit crate in 3D world space.
- Marks any non-empowered deposit crates with a distinct ground diamond whenever you hold matching coloured crystals in your backpack.
- Shows live backpack counts for raw and coloured Senntisten crystals (`Raw`, `R`, `B`, `G`, `Y`).
- Plays a clear chime when empowerment switches while you are in the matching Agility or Divination area.
- Tracks live XP/hr, session XP gained, progress toward each skill's 800,000 XP Throne Room cap, and estimated time remaining (ETA).
- Provides a draggable in-game HUD and customizable Plugin Hub Settings.

#### Supported activities

Agility (6 Manual Auto-cycles around the Refinatrix) and Divination (Senntisten crystals, storage bin, and 4 coloured deposit crates) inside The Empty Throne Room.

Does **not** track or interfere with activities outside The Empty Throne Room.

#### Modules & Overlays settings

- **Enable Agility module** turns 3D highlights, HUD info, and alerts for Manual Auto-cycles on or off.
- **Enable Divination module** turns 3D crate highlights, inventory crystal markers, HUD info, and alerts on or off.
- **Show 3D World Overlays** toggles all tile outlines, diamonds, and elevated beacons on or off.
- **Overlays Always On Top** lets 3D highlights render above surrounding world geometry, or obey normal depth occlusion when unchecked.
- **Always Show HUD (reposition)** keeps the HUD visible anywhere in the game world so you can drag it into your preferred spot before entering the Throne Room.
- **Reset Session XP/hr** clears your current session XP/hr and ETA without affecting your saved 800,000 XP cap progress.
- **Reset HUD Position** returns the draggable HUD back to its default screen coordinates.

#### Alerts & Timing settings

- **Enable Sound Alerts** turns all plugin audio chimes on or off.
- **Alert on Empowered Switch** plays a sound when the active Agility bike or empowered crystal colour rotates while you are in that area.
- **Alert on Wrong Bike / Node** warns you if you stay on a non-empowered Manual Auto-cycle.
- **Alert on Idle** plays a reminder sound if you stop gaining activity/XP past your Idle Threshold (off by default).
- **Alert Volume** adjusts sound playback volume from 0% to 100%.
- **Idle Threshold** sets how many seconds (4–20s) without activity before marking you idle.
- **Alert Cooldown** sets the minimum delay (1–15s) between repeated alerts of the same type.

#### Permissions

No permissions are required. Both permissions below are strictly **optional**, and everything above works even if you leave both unchecked:

- **Chat Access (optional):** Used locally inside The Empty Throne Room to read game system messages for 800,000 XP cap notices and empowered crystal announcements. Chat messages are never modified and never leave your client.
- **Tracking (optional):** Used locally to save cap-completion state per character instead of sharing one profile across accounts.
- **Combined permissions:** If both Chat Access and Tracking are enabled and a system chat message confirms reaching the 800,000 XP cap, that completion status is stored locally under your character's tracking profile. No external network requests are ever made.

#### Data Protection

This plugin runs locally in the game client. It reads relevant local game information (player coordinates, XP, nearby Throne Room objects, backpack crystals, local progress variables, and optional system chat or tracking identifier) solely to provide overlays, alerts, and stats. Settings and cap completion state are saved locally where applicable. It has no analytics, external network requests, or automatic data sharing.

#### EULA

This Plugin uses software licensed by Jagex to the developer under the terms of the Jagex End User Licence Agreement (EULA) found at [https://legal.jagex.com/docs/terms/eula](https://legal.jagex.com/docs/terms/eula) (and all terms incorporated into it by reference). The development and any use of the Plugin is at all times subject to the Jagex EULA.

#### Feedback and collaboration

Contact email: `a@arhamjs.com`

If you have any questions, bug reports, or feedback, please open an issue on [GitHub Issues](https://github.com/Arham4/empty-throne-room-helper-rs3-plugin/issues) or post in the RuneScape Plugin Portal Discord ([https://dsc.gg/rspp](https://dsc.gg/rspp)).

Anyone wishing to collaborate or contribute improvements is welcome to open a pull request on the [GitHub repository](https://github.com/Arham4/empty-throne-room-helper-rs3-plugin).
