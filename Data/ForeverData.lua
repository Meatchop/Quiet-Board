local _, QB = ...

local Data = {}
QB.Data = Data

---------------------------------------------------------------------------
-- Category Definitions (Order in Sidebar + Display Metadata)
---------------------------------------------------------------------------

Data.CATEGORIES = {
    { id = "all",        label = "All Listings",        short = "All",       color = { 0.85, 0.88, 0.92 }, isVirtual = true },
    { id = "raids",      label = "Raids",               short = "Raids",     color = { 1.00, 0.55, 0.25 } },
    { id = "dungeons",   label = "Dungeons",            short = "Dungeons",  color = { 0.40, 0.78, 1.00 } },
    { id = "pvp",        label = "PvP & Battlegrounds", short = "PvP / BG",  color = { 0.95, 0.35, 0.35 } },
    { id = "services",   label = "Tank / Heal Services",short = "Services",  color = { 0.35, 0.92, 0.60 } },
    { id = "summons",    label = "Summons & Portals",   short = "Summons",   color = { 0.72, 0.52, 1.00 } },
    { id = "enchanting", label = "Enchanting",          short = "Enchants",  color = { 0.95, 0.45, 0.88 } },
    { id = "lockboxes",  label = "Lockboxes",           short = "Lockbox",   color = { 1.00, 0.85, 0.30 } },
    { id = "crafting",   label = "Professions",         short = "Crafting",  color = { 0.85, 0.68, 0.42 } },
    { id = "guilds",     label = "Guild Recruitment",   short = "Guilds",    color = { 0.32, 0.88, 0.32 } },
    { id = "buffs",      label = "World Buffs & Layers",short = "Buffs/Lyr", color = { 1.00, 0.92, 0.55 } },
    { id = "trade",      label = "Trade (WTS / WTB)",   short = "Trade",     color = { 0.96, 0.74, 0.32 } },
    { id = "other",      label = "Other / General",     short = "Other",     color = { 0.62, 0.66, 0.72 } },
}

Data.CATEGORY_BY_ID = {}
for i = 1, #Data.CATEGORIES do
    Data.CATEGORY_BY_ID[Data.CATEGORIES[i].id] = Data.CATEGORIES[i]
end

Data.SCORABLE_CATEGORIES = {
    "raids", "dungeons", "pvp", "services", "summons", "enchanting",
    "lockboxes", "crafting", "guilds", "buffs", "trade",
}

-- 6 Native Blizzard Hanging Bottom Tabs (PanelTabButtonTemplate)
Data.NATIVE_TABS = {
    { id = "all",      label = "Browse",   title = "Bulletin Board",    categories = nil },
    { id = "raids",    label = "Raids",    title = "Raids",             categories = { raids = true } },
    { id = "dungeons", label = "Dungeons", title = "Dungeons",          categories = { dungeons = true } },
    { id = "services", label = "Services", title = "Services & Trade",  categories = { services = true, summons = true, enchanting = true, lockboxes = true, crafting = true, buffs = true, trade = true } },
    { id = "guilds",   label = "Guilds",   title = "Guild Recruitment", categories = { guilds = true } },
    { id = "filters",  label = "Filters",  title = "Chat Filters",      isFilters = true },
}

Data.NATIVE_TAB_BY_ID = {}
for i = 1, #Data.NATIVE_TABS do
    Data.NATIVE_TAB_BY_ID[Data.NATIVE_TABS[i].id] = Data.NATIVE_TABS[i]
end

Data.POLICY_OPTIONS = {
    { id = "ALWAYS_SHOW", label = "Always Show" },
    { id = "DEDUPE",      label = "Quiet (Show Once)" },
    { id = "BOARD_ONLY",  label = "Silence (Hide in Chat)" },
}

---------------------------------------------------------------------------
-- WoW Forever Raids (BigWigs_Forever / ForeverDungeonJournal)
---------------------------------------------------------------------------

Data.RAIDS = {
    {
        id = "barrow_deeps",
        name = "The Barrow Deeps",
        short = "Barrow Deeps",
        savedMatch = "barrow deeps",
        aliases = { "barrow deeps", "the barrow deeps", "barrow", "barow" },
        contextAliases = { "bd", "tbd" }, -- require group/raid context
    },
    {
        id = "onyxia",
        name = "Onyxia's Lair",
        short = "Onyxia",
        savedMatch = "onyxia",
        aliases = { "onyxia", "onyxias", "onyxia's", "ony", "onyx", "nixia" },
        contextAliases = {},
    },
    {
        id = "hyjal_summit",
        name = "Hyjal Summit",
        short = "Hyjal Summit",
        savedMatch = "hyjal",
        aliases = { "hyjal summit", "hyjal", "mount hyjal", "mt hyjal" },
        contextAliases = { "hs", "mh" }, -- avoids hearthstone false positives
    },
    {
        id = "molten_core",
        name = "Molten Core",
        short = "Molten Core",
        savedMatch = "molten core",
        aliases = { "molten core" },
        contextAliases = { "mc" },
    },
    {
        id = "bwl",
        name = "Blackwing Lair",
        short = "BWL",
        savedMatch = "blackwing lair",
        aliases = { "blackwing lair", "blackwing" },
        contextAliases = { "bwl" },
    },
}

Data.RAID_BY_ID = {}
for i = 1, #Data.RAIDS do
    Data.RAID_BY_ID[Data.RAIDS[i].id] = Data.RAIDS[i]
end

---------------------------------------------------------------------------
-- WoW Forever + Classic Dungeons (Complete 35-dungeon catalog from FDJ)
---------------------------------------------------------------------------

Data.DUNGEON_BRACKETS = {
    { id = "13_25", label = "Levels 13-25", minStart = 1,  maxStart = 25 },
    { id = "26_39", label = "Levels 26-39", minStart = 26, maxStart = 39 },
    { id = "40_51", label = "Levels 40-51", minStart = 40, maxStart = 51 },
    { id = "52_60", label = "Levels 52-60", minStart = 52, maxStart = 60 },
}

Data.DUNGEONS = {
    { id = "rfc",     name = "Ragefire Chasm",               minLvl = 13, maxLvl = 18, aliases = { "ragefire", "rfc" } },
    { id = "hot",     name = "Hall of Thanes",               minLvl = 13, maxLvl = 20, aliases = { "hall of thanes", "halls of thanes", "thanes" }, contextAliases = { "hot", "ht" } },
    { id = "rol",     name = "Ruins of Lordaeron",           minLvl = 15, maxLvl = 22, aliases = { "ruins of lordaeron", "lordaeron" }, contextAliases = { "rol", "rl" } },
    { id = "wc",      name = "Wailing Caverns",              minLvl = 15, maxLvl = 24, aliases = { "wailing caverns", "wailing" }, contextAliases = { "wc" } },
    { id = "dm_vc",   name = "The Deadmines",                minLvl = 17, maxLvl = 26, aliases = { "deadmines", "deadmine", "vancleef" }, contextAliases = { "vc", "dm" } },
    { id = "sfk",     name = "Shadowfang Keep",              minLvl = 20, maxLvl = 30, aliases = { "shadowfang", "sfk" } },
    { id = "bfd",     name = "Blackfathom Deeps",            minLvl = 24, maxLvl = 32, aliases = { "blackfathom", "bfd" } },
    { id = "stocks",  name = "The Stockade",                 minLvl = 24, maxLvl = 32, aliases = { "stockade", "stockades", "stocks", "sw stocks" } },
    { id = "exca",    name = "Excavation Site: Wetlands",    minLvl = 26, maxLvl = 33, aliases = { "excavation site", "excavation", "exca" } },
    { id = "dala",    name = "City of Dalaran",              minLvl = 28, maxLvl = 35, aliases = { "city of dalaran", "dalaran" }, contextAliases = { "dala", "dal" } },
    { id = "gnomer",  name = "Gnomeregan",                   minLvl = 29, maxLvl = 38, aliases = { "gnomeregan", "gnomer", "gnomergan" } },
    { id = "rfk",     name = "Razorfen Kraul",               minLvl = 29, maxLvl = 38, aliases = { "razorfen kraul", "rfk", "kraul" } },
    { id = "sm_gy",   name = "Scarlet Monastery: Graveyard", minLvl = 30, maxLvl = 38, aliases = { "sm gy", "smgy", "sm graveyard", "scarlet graveyard" } },
    { id = "sm_lib",  name = "Scarlet Monastery: Library",   minLvl = 33, maxLvl = 41, aliases = { "sm lib", "smlib", "sm library", "scarlet library" }, contextAliases = { "lib" } },
    { id = "drowned", name = "The Drowned City",             minLvl = 35, maxLvl = 42, aliases = { "drowned city", "the drowned city", "drowned" } },
    { id = "sm_arm",  name = "Scarlet Monastery: Armory",    minLvl = 36, maxLvl = 44, aliases = { "sm arm", "smarm", "sm armory", "scarlet armory" }, contextAliases = { "armory" } },
    { id = "rfd",     name = "Razorfen Downs",               minLvl = 37, maxLvl = 46, aliases = { "razorfen downs", "rfd" } },
    { id = "sm_cath", name = "Scarlet Monastery: Cathedral", minLvl = 38, maxLvl = 46, aliases = { "sm cath", "smcath", "sm cathedral", "scarlet cathedral", "scarlet monastery" }, contextAliases = { "sm", "cath", "cathedral" } },
    { id = "kroldok", name = "Krol'dok Stronghold",          minLvl = 40, maxLvl = 47, aliases = { "krol'dok", "kroldok", "krol dok", "stronghold" } },
    { id = "ulda",    name = "Uldaman",                      minLvl = 41, maxLvl = 51, aliases = { "uldaman", "ulda", "uld" } },
    { id = "zf",      name = "Zul'Farrak",                   minLvl = 44, maxLvl = 54, aliases = { "zul'farrak", "zulfarrak", "zul farrak", "zf" } },
    { id = "mara",    name = "Maraudon",                     minLvl = 46, maxLvl = 55, aliases = { "maraudon", "mara", "princess run" } },
    { id = "alcaz",   name = "Alcaz Prison",                 minLvl = 48, maxLvl = 55, aliases = { "alcaz prison", "alcaz" } },
    { id = "st",      name = "Sunken Temple",                minLvl = 50, maxLvl = 60, aliases = { "sunken temple", "atal'hakkar", "sunken" }, contextAliases = { "st" } },
    { id = "brd",     name = "Blackrock Depths",             minLvl = 52, maxLvl = 60, aliases = { "blackrock depths", "brd", "emp run", "arena anger", "lava run" } },
    { id = "dme",     name = "Dire Maul: East",              minLvl = 54, maxLvl = 60, aliases = { "dire maul east", "dm east", "dme", "dmeast", "jump run" } },
    { id = "blackmaw",name = "Blackmaw Hold",                minLvl = 55, maxLvl = 60, aliases = { "blackmaw hold", "blackmaw" }, contextAliases = { "bmh" } },
    { id = "lbrs",    name = "Lower Blackrock Spire",        minLvl = 55, maxLvl = 60, aliases = { "lower blackrock", "lower spire", "lbrs" } },
    { id = "dmw",     name = "Dire Maul: West",              minLvl = 56, maxLvl = 60, aliases = { "dire maul west", "dm west", "dmw", "dmwest" } },
    { id = "dmn",     name = "Dire Maul: North",             minLvl = 56, maxLvl = 60, aliases = { "dire maul north", "dm north", "dmn", "dmnorth", "tribute", "dmt", "dire maul" } },
    { id = "scholo",  name = "Scholomance",                  minLvl = 58, maxLvl = 60, aliases = { "scholomance", "scholo" } },
    { id = "shaper",  name = "Shaper's Terrace",             minLvl = 58, maxLvl = 60, aliases = { "shaper's terrace", "shapers terrace", "shaper terrace", "terrace" }, contextAliases = { "shaper" } },
    { id = "strat_l", name = "Stratholme: Living",           minLvl = 58, maxLvl = 60, aliases = { "strat live", "strat living", "stratlive", "stratholme live", "live strat" } },
    { id = "strat_u", name = "Stratholme: Undead",           minLvl = 58, maxLvl = 60, aliases = { "strat ud", "strat undead", "stratud", "ud strat", "baron run", "stratholme", "strat" } },
    { id = "ubrs",    name = "Upper Blackrock Spire",        minLvl = 59, maxLvl = 60, aliases = { "upper blackrock", "upper spire", "ubrs", "jed rend", "rend run" } },
}

Data.DUNGEON_BY_ID = {}
for i = 1, #Data.DUNGEONS do
    Data.DUNGEON_BY_ID[Data.DUNGEONS[i].id] = Data.DUNGEONS[i]
end

---------------------------------------------------------------------------
-- WoW Forever Battlegrounds & PvP Activities (Includes Forever's Darkspear Islands)
---------------------------------------------------------------------------

Data.BATTLEGROUNDS = {
    {
        id = "wsg",
        name = "Warsong Gulch",
        short = "WSG",
        minLvl = 10,
        maxLvl = 60,
        aliases = { "warsong gulch", "warsong", "wsg" },
        contextAliases = {},
    },
    {
        id = "ab",
        name = "Arathi Basin",
        short = "AB",
        minLvl = 20,
        maxLvl = 60,
        aliases = { "arathi basin" },
        contextAliases = { "ab" },
    },
    {
        id = "di",
        name = "Darkspear Islands",
        short = "Darkspear",
        minLvl = 30,
        maxLvl = 60,
        aliases = { "darkspear islands", "darkspear island", "darkspear clash" },
        contextAliases = { "di", "darkspear" },
    },
    {
        id = "av",
        name = "Alterac Valley",
        short = "AV",
        minLvl = 51,
        maxLvl = 60,
        aliases = { "alterac valley" },
        contextAliases = { "av" },
    },
    {
        id = "wpvp",
        name = "World PvP",
        short = "World PvP",
        minLvl = 1,
        maxLvl = 60,
        aliases = { "wpvp", "world pvp", "gurubashi", "stv arena" },
        contextAliases = { "arena", "tarren mill", "southshore", "city raid", "astranaar", "crossroads" },
    },
}

Data.BG_BY_ID = {}
for i = 1, #Data.BATTLEGROUNDS do
    Data.BG_BY_ID[Data.BATTLEGROUNDS[i].id] = Data.BATTLEGROUNDS[i]
end

---------------------------------------------------------------------------
-- Contextual Sub-Filter Chips per Category
---------------------------------------------------------------------------

Data.SUBFILTERS = {
    all = {
        { id = "offer",    label = "Offering" },
        { id = "seek",     label = "Seeking" },
        { id = "fav",      label = "Favorites ★" },
    },
    raids = {
        { id = "raid_barrow_deeps", label = "Barrow Deeps", group = "raid" },
        { id = "raid_onyxia",       label = "Onyxia",       group = "raid" },
        { id = "raid_hyjal_summit", label = "Hyjal Summit", group = "raid" },
        { id = "need_tank",         label = "Need Tank" },
        { id = "need_heal",         label = "Need Heal" },
        { id = "hide_hr",           label = "Hide HR" },
        { id = "hide_saved",        label = "Hide Saved" },
    },
    dungeons = {
        { id = "near_level", label = "Near My Level" },
        { id = "need_tank",  label = "Need Tank" },
        { id = "need_heal",  label = "Need Heal" },
        { id = "hide_paid",  label = "Hide Paid" },
    },
    pvp = {
        { id = "bg_wsg",    label = "Warsong Gulch" },
        { id = "bg_ab",     label = "Arathi Basin" },
        { id = "bg_di",     label = "Darkspear Islands" },
        { id = "bg_av",     label = "Alterac Valley" },
        { id = "bg_wpvp",   label = "World PvP" },
        { id = "need_heal", label = "Need Heal" },
    },
    services = {
        { id = "offer",     label = "Offering" },
        { id = "seek",      label = "Seeking" },
        { id = "svc_tank",  label = "Tank" },
        { id = "svc_heal",  label = "Healer" },
    },
    summons = {
        { id = "sub_summon", label = "Summons" },
        { id = "sub_portal", label = "Portals / Food" },
        { id = "offer",      label = "Offering" },
        { id = "seek",       label = "Seeking" },
    },
    enchanting = {
        { id = "offer", label = "Offering" },
        { id = "seek",  label = "Seeking" },
    },
    lockboxes = {
        { id = "offer", label = "Offering" },
        { id = "seek",  label = "Seeking" },
    },
    crafting = {
        { id = "offer", label = "Offering" },
        { id = "seek",  label = "Seeking" },
    },
    guilds = {
        { id = "vibe_casual",   label = "Casual / Leveling" },
        { id = "vibe_semihc",   label = "Semi-HC" },
        { id = "vibe_hardcore", label = "Hardcore" },
        { id = "vibe_pvp",      label = "PvP" },
    },
    buffs = {
        { id = "sub_wbuff", label = "World Buffs" },
        { id = "sub_layer", label = "Layers" },
    },
    trade = {
        { id = "offer", label = "WTS" },
        { id = "seek",  label = "WTB" },
    },
    other = {},
}
