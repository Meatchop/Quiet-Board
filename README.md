# QuietBoard (`/qb`)

A lightweight World of Warcraft Forever (`16001`) addon that **deduplicates repeated public chat announcements** (Trade, LFG, World, General, Yell) while turning them into a **native Blizzard Bulletin Board**.

Party, Raid, Guild, Officer, Instance, and Whisper chat are **never** touched — and players currently in your party, raid, guild, or friends list are automatically exempt.

---

## Features (`v1.1.0`)

* **100% Native Blizzard UI (`16001` FrameXML)**
  * Built directly on Blizzard's `PortraitFrameTemplate`, `ShowUIPanel` docking, `SearchBoxTemplate`, `WowStyle1FilterDropdownTemplate`, `InsetFrameTemplate`, `WowScrollBoxList` + `MinimalScrollBar`, hanging `PanelTabButtonTemplate` tabs (`Browse`, `Groups`, `Services`, `Guilds`), and `MenuUtil.CreateContextMenu` right-click menus.
  * Integrates natively with **Blizzard's Addon Compartment** (minimap drawer), **Options → Keybindings → AddOns** (`Toggle Bulletin Board`), and **Game Menu → Options → AddOns → QuietBoard** (`Settings.RegisterCanvasLayoutCategory`).
  * Clean single-line scannable rows with click-to-select bottom detail preview (including native clickable `[Item]` / `[Enchant]` / `[Spell]` hyperlinks) and classic `Whisper` / `Invite` action buttons.
* **Semantic Public Chat Deduplication**
  * Shows each unique public ad **once** in chat and suppresses repeats while silently refreshing that player's single row on the board.
  * Catches both exact copies **and** reworded repeat macros using pure-Lua 24-dim domain vector cosine similarity + token overlap.
  * **Per-Category Chat Behavior** (configured in **Options → AddOns → QuietBoard**): choose **Show Once**, **Board Only (Hide in Chat)**, or **Always Show** per category.
  * **Meaningful-Delta Bypass:** Urgent updates (e.g. a raid LFM shifting to `LF1M` / `last spot`) still appear once in chat.
  * **Cross-Alt Syndicate Dedupe:** Optionally groups identical long ads posted by rotating alt accounts.
  * **Multi-ChatFrame & Modern Engine Safe:** Uses `lineID` decision caching across multiple chat tabs, `issecretvalue()` / `InChatMessagingLockdown()` fail-open protection, and full support for two-word WoW Forever character names with spaces.
* **Built for WoW Forever**
  * **Groups (`Raids & Dungeons`):** Dedicated filters for **The Barrow Deeps**, **Onyxia's Lair**, and **Hyjal Summit**, Classic + Forever dungeons (`Hall of Thanes`, `Ruins of Lordaeron`, `Excavation Site: Wetlands`, `City of Dalaran`, `The Drowned City`, `Krol'dok Stronghold`, `Alcaz Prison`, `Blackmaw Hold`, `Shaper's Terrace`), `Near My Level`, `Hide HR`, `Hide Saved` (`GetSavedInstanceInfo`), and `Hide Paid`.
  * **Services & Trade:** Separates paid Tank/Healer services from unpaid dungeon LFM, plus Summons & Portals, Forever Enchanting (`2H Spellblasting`, `Insight`, `Neck Enchants`, `Crusader`), Lockboxes, Professions, World Buffs & Layers, and Trade (`WTS`/`WTB`/`B>`/`S>`).
  * **Guild Recruitment:** Extracts `<Guild Name>` tags (safely ignoring summon bot brackets like `<SUMMON TANARIS 2G>`) with Casual / Semi-HC / Hardcore / PvP filters.
  * **Watchlist Alerts & Offline Trainer:** Pin custom Watchlist alerts in Options → AddOns, and optionally retrain `Data/SemanticModel.lua` offline with `Tools/train_model.py`.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/qb` | Toggle the native Bulletin Board panel |
| `/qb config` | Open QuietBoard in **Options → AddOns** |
| `/qb test` | Inject realistic Forever Trade/LFG test messages |
| `/qb pause` | Pause or resume public chat suppression |
| `/qb clear` | Clear active listings and dedupe history |

---

## Installation

1. Install via **CurseForge** or download the latest release zip from [GitHub Releases](https://github.com/Meatchop/Quiet-Board/releases).
2. Extract `QuietBoard` into `World of Warcraft\_forever_\Interface\AddOns\QuietBoard`.
3. Reload UI (`/reload`) and open via the **Addon Compartment**, a keybind in **Options → Keybindings**, or `/qb`.
