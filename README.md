# QuietBoard (`/qb`)

A lightweight World of Warcraft Forever (`16001`) addon that **deduplicates repeated public chat announcements** (Trade, LFG, World, General, Yell) while turning them into a **clean, live, semantically filterable listing board**.

Party, Raid, Guild, Officer, Instance, and Whisper chat are **never** touched — and players currently in your party, raid, guild, or friends list are automatically exempt.

---

## Features

* **Semantic Public Chat Deduplication**
  * Shows each unique public ad **once** in chat and suppresses repeats while silently refreshing that player's single row on the board (`last seen` + repost count).
  * Catches both exact copies **and** reworded repeat macros using pure-Lua 24-dim domain vector cosine similarity + token overlap.
  * **Per-Category 3-Way Chat Policy:** Toggle any category in the sidebar between **`1x`** (*Show Once*), **`Q`** (*Board Only / Quiet*), and **`All`** (*Always Show*).
  * **Meaningful-Delta Bypass:** Urgent updates (e.g. a raid LFM shifting to `LF1M` / `last spot`) can still appear once in chat.
  * **Cross-Alt Syndicate Dedupe:** Optionally groups identical long ads posted by rotating level-1 alts into a single listing.
  * **Multi-ChatFrame & Modern Engine Safe:** Uses `lineID` decision caching so multiple chat tabs behave identically, with `issecretvalue()` and `InChatMessagingLockdown()` fail-open protection.
* **Categorized Live Listing Browser (`/qb`)**
  * **Raids:** Dedicated chips for **The Barrow Deeps**, **Onyxia's Lair**, and **Hyjal Summit**, plus `Need Tank`, `Need Heal`, `Hide HR`, and `Hide Saved` (via `GetSavedInstanceInfo`).
  * **Dungeons:** Supports Classic and WoW Forever dungeons (`Hall of Thanes`, `Ruins of Lordaeron`, `Excavation Site: Wetlands`, `City of Dalaran`, `The Drowned City`, `Krol'dok Stronghold`, `Alcaz Prison`, `Blackmaw Hold`, `Shaper's Terrace`) with a **`Near My Level`** filter.
  * **Tank / Healer Services:** Separates paid tank/healer services (`for hire`, `fee`, `1st orb`, `unneeded loot`) from normal unpaid dungeon LFM.
  * **Summons & Portals**, **Enchanting**, **Lockboxes**, **Professions**, **Guild Recruitment** (`<Guild>` extraction + Casual / Semi-HC / Hardcore / PvP filters), **World Buffs & Layers**, and **Trade (WTS / WTB)**.
  * **Hybrid Text + Semantic Search:** Searches both literal text and meaning (e.g., searching `"open locked chest"` surfaces Rogue lockbox ads; `"weapon glow"` surfaces Crusader/Fiery enchanters).
  * **Interactive Rows:** Native clickable `[Item]` / `[Enchant]` / `[Spell]` hyperlinks, one-click **Whisper** with `[Whispered]` session memory, Favorite (`★`) pinning, local Mute list (without using Blizzard's Ignore cap), **Why Matched?** explainability inspector, and right-click **Teach Filter** feedback learning.
* **Watchlist / Sniper Alerts:** Pin rules to receive a subtle toast popup + optional sound whenever matching listings appear while `/qb` is closed.
* **Offline Semantic Trainer (`Tools/train_model.py`):** Optional pure-Python script to retrain classifier weights and 24-dim semantic vectors on your server's `Logs/WoWChatLog.txt` and export a drop-in `Data/SemanticModel.lua`.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/qb` | Toggle the QuietBoard listing browser |
| `/qb config` | Open Settings (cooldowns, thresholds, Watchlist, local mute & learning) |
| `/qb test` | Inject realistic Forever test messages to preview filtering & categories |
| `/qb pause` | Pause or resume public chat suppression (board keeps indexing) |
| `/qb clear` | Clear active listings and dedupe history |

---

## Installation

1. Install via **CurseForge** or download the latest release zip from [GitHub Releases](https://github.com/Meatchop/Quiet-Board/releases).
2. Extract the `QuietBoard` folder into:
   `World of Warcraft\_forever_\Interface\AddOns\QuietBoard`
3. Reload UI (`/reload`) and type `/qb`.
