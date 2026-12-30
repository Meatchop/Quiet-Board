# QuietBoard (`/qb`)

A lightweight World of Warcraft Forever (`16001`) addon that **deduplicates repeated public chat announcements** (Trade, LFG, World, General, Yell) while turning them into a **native Blizzard Bulletin Board**.

Party, Raid, Guild, Officer, Instance, and Whisper chat are **never** touched — and players currently in your party, raid, guild, or friends list are automatically exempt.

---

## Features (`v1.4.0`)

* **100% Native Blizzard UI (`16001` FrameXML)**
  * Built directly on Blizzard's `PortraitFrameTemplate`, `ShowUIPanel` docking, `SearchBoxTemplate`, `WowStyle1FilterDropdownTemplate`, `InsetFrameTemplate`, `WowScrollBoxList` + `MinimalScrollBar`, hanging `PanelTabButtonTemplate` tabs (`Trade`, `Summons`, `Mage`, `Professions`, `Guilds`, `Other`, `Filters`), and `MenuUtil.CreateContextMenu` right-click menus.
  * Integrates natively with **Blizzard's Addon Compartment** (minimap drawer), **Options → Keybindings → AddOns** (`Toggle Bulletin Board`), and **Game Menu → Options → AddOns → QuietBoard** (`Settings.RegisterCanvasLayoutCategory`).
  * Clean single-line scannable rows (`Player`, `Activity`, sortable `Location`, `Announcement`, `Age`) with live `listings · hidden` session counts, click-to-select bottom detail preview (including native clickable `[Item]` / `[Enchant]` / `[Spell]` hyperlinks), right-click `Check Location (/who)`, and classic `Whisper` / `Invite` action buttons.
* **1-to-1 Per-Tab Chat Filters (`Always Show` / `Quiet (1x)` / `Silence`)**
  * Dedicated **`Filters`** tab (mirrored 1-to-1 in **Options → AddOns → QuietBoard**) has one row per board tab: **Trade**, **Summons**, **Mage**, **Professions**, **Guilds** (`Always Show` / `Quiet (1x)` / `Silence`), plus **Other** (`Always Show` / `Quiet (1x)` — never silenced on the first post so LFM, world buffs, and casual chat stay safe), with quick `All Quiet` / `Silence All` buttons.
  * **Ad-vs-Conversation Gate:** Silence mode only hides confirmed ads (`adScore`), protecting normal questions and casual public chat from false positives.
  * Catches both exact copies **and** reworded repeat macros using pure-Lua 24-dim domain vector cosine similarity + token overlap.
  * **Meaningful-Delta Bypass:** Urgent updates (e.g. a raid LFM shifting to `LF1M` / `last spot`) still appear once in chat.
  * **Cross-Alt Syndicate Dedupe:** Optionally groups identical long ads posted by rotating alt accounts.
  * **Multi-ChatFrame & Modern Engine Safe:** Uses `lineID` decision caching across multiple chat tabs, `issecretvalue()` / `InChatMessagingLockdown()` fail-open protection, and full support for two-word WoW Forever character names with spaces.
* **Built for WoW Forever**
  * **Dedicated Commerce & Service Tabs:** Every captured listing routes cleanly into **Trade** (`WTS` / `WTB` / `B>` / `S>`), **Summons** (Warlock summons), **Mage** (Portals, Conjured Food & Water, Mage Boosts, and other Mage services), **Professions** (Forever Enchanting like `2H Spellblasting` / `Insight` / `Neck Enchants` / `Crusader`, Crafting professions, and Lockboxes), **Guilds**, or **Other** (LFM, PvP, World Buffs, Tank/Heal services, and general listings).
  * **Guild Recruitment:** Extracts `<Guild Name>` tags (safely ignoring summon bot brackets like `<SUMMON TANARIS 2G>`) with Casual / Semi-HC / Hardcore / PvP filters.
  * **Multilingual Support (All 10 WoW Forever Locales):** Pure-Lua UTF-8 accent/Cyrillic folding, Cyrillic prefix stems, CJK/Hangul bigrams, language-agnostic profession link IDs, and localized Forever dungeon/raid/BG names across English, German, French, Spanish, Portuguese, Italian, Russian, Korean, and Simplified/Traditional Chinese.
  * **Watchlist Alerts & Offline Trainer:** Pin custom Watchlist alerts in Options → AddOns, and optionally retrain `Data/SemanticModel.lua` offline with `Tools/train_model.py`.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/qb` | Toggle the native Bulletin Board panel |
| `/qb status` | Print live session counts (processed/shown/hidden), per-tab totals, and active policies |
| `/qb quiet` | Set all ad categories to **Quiet (1x)** (show once, hide repeats) |
| `/qb silence` | Set all ad categories to **Silence** (hide ads on first post; World Buffs stay visible) |
| `/qb config` | Open QuietBoard in **Options → AddOns** |
| `/qb test` | Inject realistic Forever Trade/LFG/PvP test messages |
| `/qb pause` | Pause or resume public chat suppression |
| `/qb clear` | Clear active listings and dedupe history |

---

## Installation

1. Install via **CurseForge** or download the latest release zip from [GitHub Releases](https://github.com/Meatchop/Quiet-Board/releases).
2. Extract `QuietBoard` into `World of Warcraft\_forever_\Interface\AddOns\QuietBoard`.
3. Reload UI (`/reload`) and open via the **Addon Compartment**, a keybind in **Options → Keybindings**, or `/qb`.
