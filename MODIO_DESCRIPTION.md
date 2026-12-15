# Empty Throne Room Helper — Mod.io Listing Description

> Copy the sections below into your mod.io plugin listing description after replacing the placeholder email address (matching `contactEmailAddress` in `plugin.json`) and feedback channel URL.

---

## Overview

**Empty Throne Room Helper** is a lightweight, strictly read-only RuneScape 3 client plugin that assists players skilling inside **The Empty Throne Room**:

- **Agility (Manual Auto-cycles):** Highlights the currently empowered bike in 3D world space, alerts you if empowerment shifts or you are pedaling a non-empowered bike / idle, and tracks live XP/hr and progress toward the 800,000 XP cap.
- **Divination (Senntisten Crystals):** Displays the active empowered crystal colour in the HUD, highlights the matching deposit crate in 3D world space, alerts on rotation, and tracks remaining 800,000 XP cap.
- **Mining (Dark Animica — Optional):** Toggleable module that highlights active rockertunity spawns on the 4 Dark animica formations and alerts when mining goes idle.
- **Sentient Letters (MQC Checklist):** Compact 4-step HUD checklist for *Pontifex Madromurt*, *Pontifex Nabor*, *Pontifex Bilrach*, and the *Damaged digsite letter* (auto-updated when `chatAccess` is granted, or toggleable manually).

This plugin is 100% read-only: it never automates gameplay, simulates input, sends server actions, or predicts hidden game state.

---

## Email

The contact email address for this plugin is `REPLACE_WITH_DEDICATED_CONTACT_EMAIL`.

*(Note: Under Data Protection Case 1 below, a public data-rights contact email is not required to be displayed publicly on the listing if omitted from public text, though `contactEmailAddress` in `plugin.json` must remain populated with a valid dedicated contact email for Jagex moderation metadata.)*

---

## Feedback and collaboration

Feedback and bug reports for this plugin should be submitted to the plugin's thread in the RuneScape Plugin Portal Discord (`<REPLACE_WITH_DISCORD_CHANNEL_LINK>`) or via [GitHub Issues](https://github.com/Arham4/the-empty-throne-room-rs3-plugin/issues).

Anyone wishing to collaborate on this plugin should discuss proposed changes in that Discord channel or open a pull request on the [GitHub repository](https://github.com/Arham4/the-empty-throne-room-rs3-plugin). Contributions must preserve the plugin's strictly read-only, zero-automation, zero-network design.

---

## EULA

This Plugin uses software licensed by Jagex to the developer under the terms of the Jagex End User Licence Agreement (EULA) found at https://legal.jagex.com/docs/terms/eula (and all terms incorporated into it by reference). The development and any use of the Plugin is at all times subject to the Jagex EULA.

---

## Permissions

No permissions are required (`requiredPermissions: []`). Both permissions below are strictly **optional** (`optionalPermissions`), and the plugin remains fully functional if you decline either or both:

- **`chatAccess` (Optional):**
  This plugin requests the `chatAccess` permission. This permission is used strictly locally to read in-game system messages while inside The Empty Throne Room in order to detect 800,000 XP cap notices, empowered crystal announcements (if emitted in chat), and Sentient Letter lore drop / hand-in updates. Chat messages are never modified and never leave the local client.

- **`trackingAccess` (Optional):**
  This plugin requests the `trackingAccess` permission. This permission is used to read a unique local identifier (`Player.GetTrackingID()`) strictly so your Sentient Letters progress and manual XP cap baselines can be saved in `PersistentDB` on a per-character basis instead of sharing a single `"default:"` profile across characters.

- **`httpAccess` (Not Requested):**
  This plugin does **not** request `httpAccess` and makes **zero** external network requests.

---

## Data Protection

**Data Protection Case 1.** Any information collected or processed by this plugin does not leave the local plugin. All user preferences, HUD positioning, manual XP baselines, and Sentient Letters checklist progress are stored strictly locally on your device using the RuneScape client's isolated `PersistentDB`, and no personal data, chat messages, or tracking identifiers are ever transmitted to any external server or third party.
