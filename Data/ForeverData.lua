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

-- 7 Native Blizzard Hanging Bottom Tabs (PanelTabButtonTemplate)
Data.NATIVE_TABS = {
    { id = "all",      label = "Browse",   title = "Bulletin Board",      categories = nil },
    { id = "raids",    label = "Raids",    title = "Raids",               categories = { raids = true } },
    { id = "dungeons", label = "Dungeons", title = "Dungeons",            categories = { dungeons = true } },
    { id = "pvp",      label = "PvP",      title = "PvP & Battlegrounds", categories = { pvp = true } },
    { id = "services", label = "Services", title = "Services & Trade",    categories = { services = true, summons = true, enchanting = true, lockboxes = true, crafting = true, buffs = true, trade = true } },
    { id = "guilds",   label = "Guilds",   title = "Guild Recruitment",   categories = { guilds = true } },
    { id = "filters",  label = "Filters",  title = "Chat Filters",        isFilters = true },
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
        aliases = {
            "barrow deeps", "the barrow deeps", "barrow", "barow",
            "tiefengrabhugel", "profondeurs des saisons", "cavernas del tumulo",
            "profundezas tumulares", "обитель", "지하굴", "深穴", "獸深地穴",
        },
        contextAliases = { "bd", "tbd" }, -- require group/raid context
    },
    {
        id = "onyxia",
        name = "Onyxia's Lair",
        short = "Onyxia",
        savedMatch = "onyxia",
        aliases = {
            "onyxia", "onyxias", "onyxia's", "ony", "onyx", "nixia",
            "onyxias hort", "repaire d'onyxia", "guarida de onyxia", "covo di onyxia", "covil da onyxia",
            "логово ониксии", "ониксия", "ониксии", "оня", "оню",
            "오닉시아", "奥妮克希亚", "奥妮", "黑龙", "奧妮克希亞", "黑龍",
        },
        contextAliases = {},
    },
    {
        id = "hyjal_summit",
        name = "Hyjal Summit",
        short = "Hyjal Summit",
        savedMatch = "hyjal",
        aliases = {
            "hyjal summit", "hyjal", "mount hyjal", "mt hyjal",
            "hyjalgipfel", "sommet d'hyjal", "cima hyjal", "vetta di hyjal", "pico hyjal",
            "гора хиджал", "хиджал", "하이잘", "海加尔", "海加爾", "海山",
        },
        contextAliases = { "hs", "mh" }, -- avoids hearthstone false positives
    },
    {
        id = "molten_core",
        name = "Molten Core",
        short = "Molten Core",
        savedMatch = "molten core",
        aliases = {
            "molten core", "geschmolzener kern", "coeur du magma", "nucleo de magma", "nucleo derretido",
            "огненные недра", "화산 심장부", "熔火之心",
        },
        contextAliases = { "mc" },
    },
    {
        id = "bwl",
        name = "Blackwing Lair",
        short = "BWL",
        savedMatch = "blackwing lair",
        aliases = {
            "blackwing lair", "blackwing", "pechschwingenhort", "repaire de l'aile noire",
            "guarida alanegra", "covil asa negra", "логово крыла тьмы", "лкт",
            "검은날개 둥지", "黑翼之巢", "黑翼",
        },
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
    { id = "rfc",     name = "Ragefire Chasm",               minLvl = 13, maxLvl = 18, aliases = { "ragefire", "rfc", "flammenschlund", "gouffre de ragefeu", "sima ignea", "cavernas igneas", "огненная пропасть", "성난불길 협곡", "怒焰裂谷" } },
    { id = "hot",     name = "Hall of Thanes",               minLvl = 13, maxLvl = 20, aliases = { "hall of thanes", "halls of thanes", "thanes", "halle der thanen", "salon de los feudales", "salle des thanes", "salao dos thanes", "чертоги танов", "영주의 전당", "领主大厅", "族長之廳" }, contextAliases = { "hot", "ht" } },
    { id = "rol",     name = "Ruins of Lordaeron",           minLvl = 15, maxLvl = 22, aliases = { "ruins of lordaeron", "lordaeron", "ruinen von lordaeron", "ruinas de lordaeron", "ruines de lordaeron", "руины лордерона", "로데론의 폐허", "洛丹伦废墟", "羅德隆廢墟" }, contextAliases = { "rol", "rl" } },
    { id = "wc",      name = "Wailing Caverns",              minLvl = 15, maxLvl = 24, aliases = { "wailing caverns", "wailing", "hohlen des wehklagens", "cavernes des lamentations", "cuevas de los lamentos", "caverna ululante", "пещеры стенаний", "통곡의 동굴", "哀嚎洞穴" }, contextAliases = { "wc" } },
    { id = "dm_vc",   name = "The Deadmines",                minLvl = 17, maxLvl = 26, aliases = { "deadmines", "deadmine", "vancleef", "todesminen", "mortemines", "minas de la muerte", "minas mortas", "мертвые копи", "죽음의 폐광", "死亡矿井", "死亡礦坑" }, contextAliases = { "vc", "dm" } },
    { id = "sfk",     name = "Shadowfang Keep",              minLvl = 20, maxLvl = 30, aliases = { "shadowfang", "sfk", "burg schattenfang", "schattenfang", "ombrecroc", "colmillo oscuro", "presa negra", "темного клыка", "그림자송곳니", "影牙城堡", "影牙" } },
    { id = "bfd",     name = "Blackfathom Deeps",            minLvl = 24, maxLvl = 32, aliases = { "blackfathom", "bfd", "tiefschwarze grotte", "brassenoire", "brazanegra", "profundezas negras", "непроглядная пучина", "검은심연", "黑暗深渊", "黑澗深淵" } },
    { id = "stocks",  name = "The Stockade",                 minLvl = 24, maxLvl = 32, aliases = { "stockade", "stockades", "stocks", "sw stocks", "das verlies", "verlies", "la prison", "mazmorras", "carcere", "тюрьма", "지하감옥", "监狱", "監獄" } },
    { id = "exca",    name = "Excavation Site: Wetlands",    minLvl = 26, maxLvl = 33, aliases = { "excavation site", "excavation", "exca", "ausgrabungsstatte", "excavaciones", "excavacion", "sitio de escavacao", "раскопки", "발굴 현장", "挖掘场", "挖掘場" } },
    { id = "dala",    name = "City of Dalaran",              minLvl = 28, maxLvl = 35, aliases = { "city of dalaran", "dalaran", "cite de dalaran", "ciudad de dalaran", "даларан", "달라란", "达拉然", "達拉然" }, contextAliases = { "dala", "dal" } },
    { id = "gnomer",  name = "Gnomeregan",                   minLvl = 29, maxLvl = 38, aliases = { "gnomeregan", "gnomer", "gnomergan", "гномреган", "놈리건", "诺莫瑞根", "諾姆瑞根" } },
    { id = "rfk",     name = "Razorfen Kraul",               minLvl = 29, maxLvl = 38, aliases = { "razorfen kraul", "rfk", "kraul", "kral der klingenhauer", "kraal de tranchebauge", "horado rajacieno", "иглошкурых", "가시덩굴 우리", "剃刀沼泽", "剃刀沼澤" } },
    { id = "sm_gy",   name = "Scarlet Monastery: Graveyard", minLvl = 30, maxLvl = 38, aliases = { "sm gy", "smgy", "sm graveyard", "scarlet graveyard", "kloster friedhof", "monastere cimetiere", "血色墓地", "血色墓園" } },
    { id = "sm_lib",  name = "Scarlet Monastery: Library",   minLvl = 33, maxLvl = 41, aliases = { "sm lib", "smlib", "sm library", "scarlet library", "kloster bibliothek", "血色图书馆", "血色圖書館" }, contextAliases = { "lib" } },
    { id = "drowned", name = "The Drowned City",             minLvl = 35, maxLvl = 42, aliases = { "drowned city", "the drowned city", "drowned", "versunkene stadt", "cite submergee", "ciudad sumergida", "cidade afogada", "затонувший город", "가라앉은 도시", "沉没之城", "沉沒之城" } },
    { id = "sm_arm",  name = "Scarlet Monastery: Armory",    minLvl = 36, maxLvl = 44, aliases = { "sm arm", "smarm", "sm armory", "scarlet armory", "kloster waffenkammer", "血色武器库", "血色軍械庫" }, contextAliases = { "armory" } },
    { id = "rfd",     name = "Razorfen Downs",               minLvl = 37, maxLvl = 46, aliases = { "razorfen downs", "rfd", "hugel der klingenhauer", "souilles de tranchebauge", "курганы иглошкурых", "가시덩굴 구릉", "剃刀高地" } },
    { id = "sm_cath", name = "Scarlet Monastery: Cathedral", minLvl = 38, maxLvl = 46, aliases = { "sm cath", "smcath", "sm cathedral", "scarlet cathedral", "scarlet monastery", "scharlachrotes kloster", "monastere ecarlate", "monasterio escarlata", "монастырь алого", "붉은십자군", "血色修道院", "血色教堂" }, contextAliases = { "sm", "cath", "cathedral" } },
    { id = "kroldok", name = "Krol'dok Stronghold",          minLvl = 40, maxLvl = 47, aliases = { "krol'dok", "kroldok", "krol dok", "stronghold", "feste krol'dok", "bastion krol'dok", "fortaleza de krol'dok", "крол'док", "크롤도크", "克罗多克", "克羅多克" } },
    { id = "ulda",    name = "Uldaman",                      minLvl = 41, maxLvl = 51, aliases = { "uldaman", "ulda", "uld", "ульдаман", "울다만", "奥达曼", "奧達曼" } },
    { id = "zf",      name = "Zul'Farrak",                   minLvl = 44, maxLvl = 54, aliases = { "zul'farrak", "zulfarrak", "zul farrak", "zf", "зул'фаррак", "зулфаррак", "줄파락", "祖尔法拉克", "祖爾法拉克" } },
    { id = "mara",    name = "Maraudon",                     minLvl = 46, maxLvl = 55, aliases = { "maraudon", "mara", "princess run", "марадон", "마라우돈", "玛拉顿", "瑪拉頓" } },
    { id = "alcaz",   name = "Alcaz Prison",                 minLvl = 48, maxLvl = 55, aliases = { "alcaz prison", "alcaz", "gefangnis von alcaz", "prison d'alcaz", "prision de alcaz", "prisao de alcaz", "алькац", "알카즈", "奥卡兹", "奧卡茲" } },
    { id = "st",      name = "Sunken Temple",                minLvl = 50, maxLvl = 60, aliases = { "sunken temple", "atal'hakkar", "sunken", "versunkener tempel", "temple englouti", "templo sumergido", "затонувший храм", "가라앉은 사원", "沉没的神庙", "沉沒的神廟" }, contextAliases = { "st" } },
    { id = "brd",     name = "Blackrock Depths",             minLvl = 52, maxLvl = 60, aliases = { "blackrock depths", "brd", "emp run", "arena anger", "lava run", "schwarzfelstiefen", "profondeurs de rochenoire", "глубины черной горы", "гчг", "검은바위 나락", "黑石深渊", "黑石深淵" } },
    { id = "dme",     name = "Dire Maul: East",              minLvl = 54, maxLvl = 60, aliases = { "dire maul east", "dm east", "dme", "dmeast", "jump run", "dusterbruch ost", "厄运东", "厄運東" } },
    { id = "blackmaw",name = "Blackmaw Hold",                minLvl = 55, maxLvl = 60, aliases = { "blackmaw hold", "blackmaw", "schwarzschlundfeste", "repaire des noiregueules", "bastion faucenegra", "gruta bocanera", "черночрев", "검은아귀", "黑喉要塞" }, contextAliases = { "bmh" } },
    { id = "lbrs",    name = "Lower Blackrock Spire",        minLvl = 55, maxLvl = 60, aliases = { "lower blackrock", "lower spire", "lbrs", "нижняя черная", "검은바위 첨탑 하층", "黑下" } },
    { id = "dmw",     name = "Dire Maul: West",              minLvl = 56, maxLvl = 60, aliases = { "dire maul west", "dm west", "dmw", "dmwest", "dusterbruch west", "厄运西", "厄運西" } },
    { id = "dmn",     name = "Dire Maul: North",             minLvl = 56, maxLvl = 60, aliases = { "dire maul north", "dm north", "dmn", "dmnorth", "tribute", "dmt", "dire maul", "dusterbruch", "hache-tripes", "la masacre", "забытый город", "혈투의 전장", "厄运北", "厄运", "厄運" } },
    { id = "scholo",  name = "Scholomance",                  minLvl = 58, maxLvl = 60, aliases = { "scholomance", "scholo", "некроситет", "스칼로맨스", "通灵学院", "通靈學院" } },
    { id = "shaper",  name = "Shaper's Terrace",             minLvl = 58, maxLvl = 60, aliases = { "shaper's terrace", "shapers terrace", "shaper terrace", "terrace", "terrasse des formers", "terrasse du faconneur", "bancal del creador", "terraco do moldador", "терраса создателя", "구체자의 정원", "塑造者之台", "塑造者殿堂" }, contextAliases = { "shaper" } },
    { id = "strat_l", name = "Stratholme: Living",           minLvl = 58, maxLvl = 60, aliases = { "strat live", "strat living", "stratlive", "stratholme live", "live strat", "斯坦索姆血色" } },
    { id = "strat_u", name = "Stratholme: Undead",           minLvl = 58, maxLvl = 60, aliases = { "strat ud", "strat undead", "stratud", "ud strat", "baron run", "stratholme", "strat", "стратхольм", "스트라솔름", "斯坦索姆" } },
    { id = "ubrs",    name = "Upper Blackrock Spire",        minLvl = 59, maxLvl = 60, aliases = { "upper blackrock", "upper spire", "ubrs", "jed rend", "rend run", "верхняя черная", "검은바위 첨탑 상층", "黑上" } },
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
        aliases = {
            "warsong gulch", "warsong", "wsg",
            "kriegshymnenschlucht", "goulet des chanteguerres", "garganta grito de guerra",
            "forra dei cantaguerra", "ravina brado guerreiro",
            "ущелье песни войны", "всг", "전쟁노래 협곡", "전노", "战歌峡谷", "战歌", "戰歌峽谷", "戰歌",
        },
        contextAliases = {},
    },
    {
        id = "ab",
        name = "Arathi Basin",
        short = "AB",
        minLvl = 20,
        maxLvl = 60,
        aliases = {
            "arathi basin", "arathibecken", "bassin arathi", "cuenca de arathi",
            "bacino d'arathi", "bacia arathi", "низина арати", "арати",
            "아라시 분지", "아라시", "阿拉希盆地", "阿拉希",
        },
        contextAliases = { "ab" },
    },
    {
        id = "di",
        name = "Darkspear Islands",
        short = "Darkspear",
        minLvl = 30,
        maxLvl = 60,
        aliases = {
            "darkspear islands", "darkspear island", "darkspear clash",
            "острова черного копья", "검은창 섬", "暗矛群岛", "暗矛島",
        },
        contextAliases = { "di", "darkspear" },
    },
    {
        id = "av",
        name = "Alterac Valley",
        short = "AV",
        minLvl = 51,
        maxLvl = 60,
        aliases = {
            "alterac valley", "alteractal", "vallee d'alterac", "valle de alterac", "vale alterac",
            "альтеракская долина", "альтерак", "알터랙 계곡", "알터랙", "奥特兰克", "奥山", "奧特蘭克", "奧山",
        },
        contextAliases = { "av" },
    },
    {
        id = "wpvp",
        name = "World PvP",
        short = "World PvP",
        minLvl = 1,
        maxLvl = 60,
        aliases = { "wpvp", "world pvp", "gurubashi", "stv arena", "открытое пвп", "필드쟁", "野外pvp" },
        contextAliases = { "arena", "tarren mill", "southshore", "city raid", "astranaar", "crossroads" },
    },
}

Data.BG_BY_ID = {}
for i = 1, #Data.BATTLEGROUNDS do
    Data.BG_BY_ID[Data.BATTLEGROUNDS[i].id] = Data.BATTLEGROUNDS[i]
end

---------------------------------------------------------------------------
-- WoW Forever Cities, Hubs & World Zones (Location Column Extraction)
-- strictAliases only match when uppercase in raw text or after a location preposition
---------------------------------------------------------------------------

Data.LOCATIONS = {
    -- Major Cities
    { id = "stormwind",    label = "Stormwind",      isCity = true, aliases = { "stormwind city", "stormwind", "sw", "sturmwind", "hurlevent", "ventormenta", "roccavento", "штормград", "шторм", "스톰윈드", "暴风城", "暴風城" } },
    { id = "ironforge",    label = "Ironforge",      isCity = true, aliases = { "ironforge", "eisenschmiede", "forgefer", "forjaz", "altaforja", "стальгорн", "아이언포지", "铁炉堡", "鐵爐堡" }, strictAliases = { "if" } },
    { id = "darnassus",    label = "Darnassus",      isCity = true, aliases = { "darnassus", "darn", "дарнас", "다르나서스", "达纳苏斯", "達納蘇斯" } },
    { id = "orgrimmar",    label = "Orgrimmar",      isCity = true, aliases = { "orgrimmar", "org", "оргриммар", "орг", "오그리마", "奥格瑞玛", "奧格瑪" }, strictAliases = { "og" } },
    { id = "undercity",    label = "Undercity",      isCity = true, aliases = { "undercity", "uc", "unterstadt", "fossoyeuse", "entranas", "cidade baixa", "подгород", "언더시티", "幽暗城" } },
    { id = "thunder_bluff",label = "Thunder Bluff",  isCity = true, aliases = { "thunder bluff", "donnerfels", "pitons du tonnerre", "cima del trueno", "penhasco do trovao", "громовой утес", "썬더 블러프", "雷霆崖" }, strictAliases = { "tb" } },
    { id = "dalaran",      label = "Dalaran",        isCity = true, aliases = { "dalaran", "даларан", "달라란", "达拉然", "達拉然" }, strictAliases = { "dala" } },
    -- Major Neutral Hubs & Common Summon / World Zones
    { id = "booty_bay",    label = "Booty Bay",      isCity = true, aliases = { "booty bay", "bb", "beutebucht", "baie du butin", "bahia del botin", "пиратская бухта", "무법항", "藏宝海湾", "藏寶海灣" } },
    { id = "tanaris",      label = "Tanaris",        aliases = { "tanaris", "gadgetzan", "gadget", "танарис", "타나리스", "塔纳利斯", "塔納利斯" } },
    { id = "epl",          label = "E. Plaguelands", aliases = { "eastern plaguelands", "epl", "light's hope", "lights hope", "lhc", "ostliche pestlander", "восточные чумные", "동부 역병지대", "东瘟疫", "東瘟疫" } },
    { id = "wpl",          label = "W. Plaguelands", aliases = { "western plaguelands", "wpl", "chillwind", "westliche pestlander", "западные чумные", "서부 역병지대", "西瘟疫" } },
    { id = "winterspring", label = "Winterspring",   aliases = { "winterspring", "everlook", "winterquell", "berceau de l'hiver", "cuna del invierno", "зимние ключи", "여명의 설원", "冬泉谷" }, strictAliases = { "ws" } },
    { id = "felwood",      label = "Felwood",        aliases = { "felwood", "songflower", "teufelswald", "gangrebois", "frondavil", "оскверненный лес", "악령의 숲", "费伍德", "費伍德" } },
    { id = "feralas",      label = "Feralas",        aliases = { "feralas", "feathermoon", "camp mojache", "diremaul", "dire maul", "фералас", "페랄라스", "菲拉斯" } },
    { id = "moonglade",    label = "Moonglade",      aliases = { "moonglade", "mondlichtung", "reflet de lune", "claro de la luna", "лунная поляна", "달의 숲", "月光林地" } },
    { id = "hyjal",        label = "Hyjal",          aliases = { "mount hyjal", "mt hyjal", "hyjal", "хиджал", "하이잘", "海加尔", "海加爾" } },
    { id = "silithus",     label = "Silithus",       aliases = { "silithus", "cenarion hold", "силитус", "실리더스", "希利苏斯", "希利蘇斯" } },
    { id = "blackrock",    label = "Blackrock Mtn",  aliases = { "blackrock mountain", "brm", "burning steppes", "searing gorge", "kargath", "thorium point", "черная гора", "검은바위 산", "黑石山" } },
    { id = "stranglethorn",label = "Stranglethorn",  aliases = { "stranglethorn", "stv", "grom'gol", "gromgol", "yojamba", "тернистая долина", "가시덤불", "荆棘谷", "荊棘谷" } },
    { id = "dustwallow",   label = "Dustwallow",     aliases = { "dustwallow", "theramore", "пылевые топи", "먼지진흙", "尘泥沼泽", "塵泥沼澤" } },
    { id = "azshara",      label = "Azshara",        aliases = { "azshara", "азшара", "아즈샤라", "艾萨拉", "艾薩拉" } },
    { id = "desolace",     label = "Desolace",       aliases = { "desolace", "пустоши", "잊혀진 땅", "凄凉之地", "淒涼之地" } },
    { id = "barrens",      label = "Barrens",        aliases = { "barrens", "crossroads", "ratchet", "степи", "불모의 땅", "贫瘠之地", "貧瘠之地" } },
    { id = "ashenvale",    label = "Ashenvale",      aliases = { "ashenvale", "astranaar", "splintertree", "ясенвый лес", "잿빛 골짜기", "灰谷" } },
    { id = "hillsbrad",    label = "Hillsbrad",      aliases = { "hillsbrad", "southshore", "tarren mill", "хилсбрад", "언덕마루", "希尔斯布莱德" } },
    { id = "wetlands",     label = "Wetlands",       aliases = { "wetlands", "menethil", "болотина", "저습지", "湿地", "濕地" } },
    { id = "badlands",     label = "Badlands",       aliases = { "badlands", "бесплодные земли", "황야의 땅", "荒芜之地", "荒蕪之地" } },
    { id = "un_goro",      label = "Un'Goro",        aliases = { "un'goro", "ungoro", "marshal's refuge", "ун'горо", "운고로", "安戈洛" } },
    { id = "blasted_lands",label = "Blasted Lands",  aliases = { "blasted lands", "выжженные земли", "저주받은 땅", "诅咒之地", "詛咒之地" } },
    { id = "swamp_sorrows",label = "Swamp of Sorrows",aliases = { "swamp of sorrows", "stonard", "болото печали", "슬픔의 늪", "悲伤沼泽", "悲傷沼澤" } },
    { id = "hinterlands",  label = "Hinterlands",    aliases = { "hinterlands", "aerie peak", "revantusk", "внутренние земли", "동부 내륙지", "辛特兰", "辛特蘭" } },
    { id = "arathi",       label = "Arathi",         aliases = { "arathi highlands", "refuge pointe", "hammerfall", "нагорье арати", "아라시 고원", "阿拉希高地" } },
    { id = "westfall",     label = "Westfall",       aliases = { "westfall", "sentinel hill", "западный край", "서부 몰락지대", "西部荒野" } },
    { id = "duskwood",     label = "Duskwood",       aliases = { "duskwood", "darkshire", "сумеречный лес", "그늘숲", "暮色森林" } },
    { id = "redridge",     label = "Redridge",       aliases = { "redridge", "lakeshire", "красногорье", "붉은마루", "赤脊山" } },
    { id = "darkshore",    label = "Darkshore",      aliases = { "darkshore", "auberdine", "темные берега", "어둠해안", "黑海岸" } },
    { id = "silverpine",   label = "Silverpine",     aliases = { "silverpine", "sepulcher", "серебряный бор", "은빛소나무", "银松森林" } },
    { id = "thousand_needles", label = "1k Needles", aliases = { "thousand needles", "shimmering flats", "тысяча игл", "버섯구름", "千针石林" } },
    { id = "stonetalon",   label = "Stonetalon",     aliases = { "stonetalon", "когтистые горы", "돌발톱", "石爪山脉" } },
}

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
