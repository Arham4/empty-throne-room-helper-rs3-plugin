# Empty Throne Room Helper — Mod.io Listing Description

> Copy the **Listing Summary** and **Description** sections below into your mod.io plugin listing after replacing the placeholder email address (matching `contactEmailAddress` in `plugin.json`) and feedback channel URL.

## Mod.io Listing Metadata (Do Not Paste Into Description Body)

- **Plugin name (1–50 ASCII chars, matches `plugin.json` `name`):**
  `Empty Throne Room Helper`
- **Summary (10–150 ASCII chars; do not repeat name or start with "This plugin..."):**
  `Read-only 3D highlights, audio alerts, and 800k XP cap tracking for Agility bikes, Divination crystals, and Dark animica rocks.`
- **Plugin listing image:** 16:9 PNG, minimum `512x288` (scales down to `112x63` in the Plugin Hub browser).
- **Tags:** Select category tags plus required permission tags for `chatAccess` and `trackingAccess`.
- **Platforms:** Select Windows, Linux, and macOS (exclude Source).
- **Zip package (`empty-throne-room-1-0-0.zip`):** Place `plugin.json`, `main.lua`, `resources/`, and `src/` directly at the top level of the zip.

---

## Overview

**Empty Throne Room Helper** is a lightweight, strictly read-only RuneScape 3 client plugin that assists players skilling inside **The Empty Throne Room**:

- **Agility (Manual Auto-cycles):** Highlights the currently empowered bike in 3D world space, alerts you if empowerment shifts or you are pedaling a non-empowered bike / idle, and tracks live XP/hr, ETA, and 800,000 XP cap progress from `FOTG2_DIGSITE_VARP1`.
- **Divination (Senntisten Crystals):** Displays the active empowered crystal colour and backpack counts in the HUD, highlights the matching deposit crate (plus non-empowered crates whose coloured crystals you hold in your inventory), alerts on rotation, and tracks remaining 800,000 XP cap progress from `FOTG2_DIGSITE_VARP2`.
- **Mining (Dark Animica — Optional):** Toggleable module (off by default) that highlights active rockertunity spawns on the 4 Dark animica formations and alerts when mining goes idle.

This plugin is 100% read-only: it never automates gameplay, simulates input, sends server actions, or predicts hidden game state.

---

## Email

The contact email address for this plugin is `REPLACE_WITH_DEDICATED_CONTACT_EMAIL`.

*(Under Data Protection Case 1 below, a public data-rights contact email is not required in the public description if omitted here, though `contactEmailAddress` in `plugin.json` must remain populated with a valid dedicated contact email for Jagex moderation metadata.)*

---

## Feedback and collaboration

Feedback and bug reports for this plugin should be submitted to the plugin's thread in the RuneScape Plugin Portal Discord (`<REPLACE_WITH_DISCORD_CHANNEL_LINK>`) or via [GitHub Issues](https://github.com/Arham4/the-empty-throne-room-rs3-plugin/issues).

Anyone wishing to collaborate on this plugin should discuss proposed changes in that Discord channel or open a pull request on the [GitHub repository](https://github.com/Arham4/the-empty-throne-room-rs3-plugin). Contributions must preserve the plugin's strictly read-only, zero-automation, zero-network design.

---

## EULA

This Plugin uses software licensed by Jagex to the developer under the terms of the Jagex End User Licence Agreement (EULA) found at [https://legal.jagex.com/docs/terms/eula](https://legal.jagex.com/docs/terms/eula) (and all terms incorporated into it by reference). The development and any use of the Plugin is at all times subject to the Jagex EULA.

---

## Permissions

No permissions are required (`requiredPermissions: []`). Both permissions below are strictly **optional** (`optionalPermissions`), and the plugin remains fully functional if you decline either or both:

- **`chatAccess` (Optional):**
  This plugin requests the `chatAccess` permission. This permission is used strictly locally to read in-game system chat messages while inside The Empty Throne Room in order to detect 800,000 XP cap notices and empowered crystal announcements (if emitted in chat). Chat messages are never modified and never leave the local client.

- **`trackingAccess` (Optional):**
  This plugin requests the `trackingAccess` permission. This permission is used to access a unique local identifier (`Player.GetTrackingID()`) so per-character cap completion and fallback progress state can be stored in `PersistentDB` on a per-character basis instead of sharing a single `"default:"` profile across characters.

- **Combined permissions:**
  When both `chatAccess` and `trackingAccess` are granted and a local system chat message confirms reaching the 800,000 XP cap inside The Empty Throne Room, the local cap-completion flag is saved to `PersistentDB` under that character's `trackingAccess` namespace. Neither permission is combined with any network access (`httpAccess` is not requested).

- **`httpAccess` (Not Requested):**
  This plugin does **not** request `httpAccess` and makes **zero** external network requests.

---

## Data Protection

**Data Protection (case 1).** This plugin uses the following local game information while active: local player coordinates, animation state, and skill XP (`Player`), nearby Empty Throne Room world objects (`LocList`), backpack crystal items (`Inventory`), local cap progress variables (`VarPlayer`), optional system chat messages (`ChatMessage`), and optional hashed character tracking identifier (`Player.GetTrackingID()`).

This information is not transmitted outside of the local plugin under any circumstances.

Plugin preferences and HUD position (`settings:*`), along with local cap-completion / fallback progress state, are stored strictly locally on your device between sessions in the RuneScape client's isolated `PersistentDB`, and no personal data, chat messages, or tracking identifiers ever leave your client.
