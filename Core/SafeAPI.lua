local ADDON_NAME, QB = ...
_G.QuietBoard = QB

QB.ADDON_NAME = ADDON_NAME
QB.VERSION = "1.4.0"

-- Native WoW Keybindings UI localization globals (used by Bindings.xml)
_G.BINDING_HEADER_QUIETBOARD = "QuietBoard"
_G.BINDING_NAME_QUIETBOARD_TOGGLE = "Toggle Bulletin Board"

local SafeAPI = {}
QB.SafeAPI = SafeAPI

local type = type
local pcall = pcall
local tostring = tostring
local string_lower = string.lower
local string_match = string.match
local string_gsub = string.gsub
local wipe = wipe or function(t)
    for k in pairs(t) do t[k] = nil end
end

---------------------------------------------------------------------------
-- Secret value & lockdown guards (WoW 12.x / Forever 16001)
---------------------------------------------------------------------------

local issecretvalue = _G.issecretvalue

function SafeAPI.IsSecret(v)
    if type(v) == "nil" or type(issecretvalue) ~= "function" then
        return false
    end
    local ok, secret = pcall(issecretvalue, v)
    return (not ok) or (secret == true)
end

function SafeAPI.PlainStr(v)
    if type(v) ~= "string" then return nil end
    if SafeAPI.IsSecret(v) then return nil end
    if v == "" then return nil end
    return v
end

function SafeAPI.PlainNum(v)
    if type(v) ~= "number" then return nil end
    if SafeAPI.IsSecret(v) then return nil end
    if v ~= v then return nil end -- NaN guard
    return v
end

function SafeAPI.InChatLockdown()
    local ci = _G.C_ChatInfo
    if ci and type(ci.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(ci.InChatMessagingLockdown)
        if ok and not SafeAPI.IsSecret(locked) and locked == true then
            return true
        end
    end
    local fn = _G.InChatMessagingLockdown
    if type(fn) == "function" then
        local ok, locked = pcall(fn)
        if ok and not SafeAPI.IsSecret(locked) and locked == true then
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Name normalization & class helpers
---------------------------------------------------------------------------

function SafeAPI.ShortName(name)
    local s = SafeAPI.PlainStr(name)
    if not s then return nil end
    local short = string_match(s, "^([^%-]+)") or s
    -- Trim outer whitespace while preserving internal spaces (e.g. "Carrot Pipwhistle")
    short = string_match(short, "^%s*(.-)%s*$")
    return (short and short ~= "") and short or nil
end

function SafeAPI.SenderKey(name)
    local s = SafeAPI.ShortName(name)
    if not s then return nil end
    return string_lower(s)
end

function SafeAPI.GetPlayerName()
    if type(_G.UnitName) ~= "function" then return nil end
    local ok, name = pcall(_G.UnitName, "player")
    if not ok then return nil end
    return SafeAPI.PlainStr(name)
end

function SafeAPI.GetPlayerLevel()
    if type(_G.UnitLevel) ~= "function" then return 60 end
    local ok, lvl = pcall(_G.UnitLevel, "player")
    if ok then
        local n = SafeAPI.PlainNum(lvl)
        if n and n > 0 then return n end
    end
    return 60
end

function SafeAPI.GetClassFromGUID(guid)
    local g = SafeAPI.PlainStr(guid)
    if not g or type(_G.GetPlayerInfoByGUID) ~= "function" then return nil end
    local ok, _, engClass = pcall(_G.GetPlayerInfoByGUID, g)
    if ok then
        return SafeAPI.PlainStr(engClass)
    end
    return nil
end

local FALLBACK_CLASS_COLORS = {
    WARRIOR     = { 0.78, 0.61, 0.43 },
    PALADIN     = { 0.96, 0.55, 0.73 },
    HUNTER      = { 0.67, 0.83, 0.45 },
    ROGUE       = { 1.00, 0.96, 0.41 },
    PRIEST      = { 1.00, 1.00, 1.00 },
    DEATHKNIGHT = { 0.77, 0.12, 0.23 },
    SHAMAN      = { 0.00, 0.44, 0.87 },
    MAGE        = { 0.25, 0.78, 0.92 },
    WARLOCK     = { 0.53, 0.53, 0.93 },
    MONK        = { 0.00, 1.00, 0.60 },
    DRUID       = { 1.00, 0.49, 0.04 },
    DEMONHUNTER = { 0.64, 0.19, 0.79 },
    EVOKER      = { 0.20, 0.58, 0.50 },
}

function SafeAPI.GetClassColor(engClass)
    if engClass and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[engClass] then
        local c = _G.RAID_CLASS_COLORS[engClass]
        return c.r or 0.85, c.g or 0.85, c.b or 0.85
    end
    local fb = engClass and FALLBACK_CLASS_COLORS[engClass]
    if fb then return fb[1], fb[2], fb[3] end
    return 0.85, 0.88, 0.92
end

function SafeAPI.GetClassHex(engClass)
    local r, g, b = SafeAPI.GetClassColor(engClass)
    return string.format("%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

---------------------------------------------------------------------------
-- Chat & social action shims (hardware click triggered)
---------------------------------------------------------------------------

function SafeAPI.AddChatFilter(event, fn)
    local cfu = _G.ChatFrameUtil
    if type(cfu) == "table" and type(cfu.AddMessageEventFilter) == "function" then
        return pcall(cfu.AddMessageEventFilter, event, fn)
    end
    local legacy = _G.ChatFrame_AddMessageEventFilter
    if type(legacy) == "function" then
        return pcall(legacy, event, fn)
    end
    return false
end

function SafeAPI.OpenWhisper(sender, prefillText)
    local target = SafeAPI.ShortName(sender) or SafeAPI.PlainStr(sender)
    if not target then return end
    local cfu = _G.ChatFrameUtil
    if prefillText and prefillText ~= "" then
        local text = "/w " .. target .. " " .. prefillText
        local openFn = (type(cfu) == "table" and cfu.OpenChat) or _G.ChatFrame_OpenChat
        if type(openFn) == "function" then
            if _G.C_Timer and _G.C_Timer.After then
                _G.C_Timer.After(0, function() pcall(openFn, text, _G.DEFAULT_CHAT_FRAME) end)
            else
                pcall(openFn, text, _G.DEFAULT_CHAT_FRAME)
            end
            return
        end
    end
    -- SendTell handles two-word Forever character names with spaces cleanly
    if type(cfu) == "table" and type(cfu.SendTell) == "function" then
        pcall(cfu.SendTell, target)
    elseif type(_G.ChatFrame_SendTell) == "function" then
        pcall(_G.ChatFrame_SendTell, target)
    elseif type(_G.ChatFrame_OpenChat) == "function" then
        pcall(_G.ChatFrame_OpenChat, "/w " .. target .. " ")
    end
end

function SafeAPI.PlaySound(kitKey, fallbackId)
    if type(_G.PlaySound) ~= "function" then return end
    local id = (_G.SOUNDKIT and _G.SOUNDKIT[kitKey]) or fallbackId
    if id then pcall(_G.PlaySound, id) end
end

function SafeAPI.FormatAge(seconds)
    if not seconds or seconds < 0 then return "0s" end
    if seconds < 60 then
        return string.format("%ds", math.floor(seconds))
    end
    local mins = math.floor(seconds / 60)
    if mins < 60 then
        return string.format("%dm", mins)
    end
    return string.format("%dh", math.floor(mins / 60))
end

function SafeAPI.InvitePlayer(sender)
    local target = SafeAPI.PlainStr(sender)
    if not target then return end
    local cpi = _G.C_PartyInfo
    if cpi and type(cpi.InviteUnit) == "function" then
        pcall(cpi.InviteUnit, target)
    elseif type(_G.InviteUnit) == "function" then
        pcall(_G.InviteUnit, target)
    end
end

function SafeAPI.BackdropTemplate()
    return (_G.BackdropTemplateMixin and "BackdropTemplate") or nil
end

function SafeAPI.Print(msg)
    local prefix = "|cFF66D9EF[QuietBoard]|r "
    if _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
        _G.DEFAULT_CHAT_FRAME:AddMessage(prefix .. tostring(msg))
    elseif type(_G.print) == "function" then
        _G.print(prefix .. tostring(msg))
    end
end

function SafeAPI.Now()
    if type(_G.GetTime) == "function" then
        return _G.GetTime()
    end
    return os.clock and os.clock() or 0
end

function SafeAPI.Epoch()
    if type(_G.time) == "function" then
        return _G.time()
    end
    return os.time and os.time() or 0
end

---------------------------------------------------------------------------
-- Roster Exemption Cache (O(1) lookup for party / raid / guild / friends)
---------------------------------------------------------------------------

local exemptGroup   = {}
local exemptGuild   = {}
local exemptFriends = {}
local senderZones   = {} -- [senderKey] = shortened zone string (passive Guild/Friend/Who cache)
local playerSelfKey = nil

local ZONE_SHORT_MAP = {
    ["stormwind city"]      = "Stormwind",
    ["eastern plaguelands"] = "E. Plaguelands",
    ["western plaguelands"] = "W. Plaguelands",
    ["blackrock mountain"]  = "Blackrock Mtn",
    ["stranglethorn vale"]  = "Stranglethorn",
    ["dustwallow marsh"]    = "Dustwallow",
    ["thousand needles"]    = "1k Needles",
    ["arathi highlands"]    = "Arathi",
    ["hillsbrad foothills"] = "Hillsbrad",
    ["stonetalon mountains"]= "Stonetalon",
    ["redridge mountains"]  = "Redridge",
    ["silverpine forest"]   = "Silverpine",
    ["elwynn forest"]       = "Elwynn",
    ["un'goro crater"]      = "Un'Goro",
    ["the barrens"]         = "Barrens",
    ["the hinterlands"]     = "Hinterlands",
    ["the deadmines"]       = "Deadmines",
    ["city of ironforge"]   = "Ironforge",
}

local NON_ZONE_CHANNEL_PATTERNS = {
    "^english", "^deutsch", "^fran", "^espa", "^portugu", "^italiano",
    "^world", "^trade", "^services", "^lookingforgroup", "^lfg", "^city$",
    "^русск", "^한국", "^中文", "^综合", "^交易",
}

function SafeAPI.ShortenZoneName(zone)
    local z = SafeAPI.PlainStr(zone)
    if not z then return nil end
    z = string_match(z, "^%s*(.-)%s*$")
    if not z or z == "" then return nil end
    local mapped = ZONE_SHORT_MAP[string_lower(z)]
    if mapped then return mapped end
    -- Strip trailing " City" (e.g. "Stormwind City" -> "Stormwind")
    local stripped = string_gsub(z, "%s+[Cc]ity$", "")
    return (stripped ~= "" and stripped) or z
end

function SafeAPI.GetPlayerZone()
    if type(_G.GetRealZoneText) == "function" then
        local ok, z = pcall(_G.GetRealZoneText)
        if ok then
            local s = SafeAPI.ShortenZoneName(z)
            if s then return s end
        end
    end
    if type(_G.GetZoneText) == "function" then
        local ok, z = pcall(_G.GetZoneText)
        if ok then
            local s = SafeAPI.ShortenZoneName(z)
            if s then return s end
        end
    end
    return nil
end

function SafeAPI.ExtractChannelZone(channelBase, event)
    if event == "CHAT_MSG_YELL" or event == "CHAT_MSG_SAY" then
        return SafeAPI.GetPlayerZone()
    end
    local ch = SafeAPI.PlainStr(channelBase)
    if not ch then return nil end
    -- Match "<Prefix> - <Zone>" (e.g. "General - Stormwind City", "LocalDefense - Tanaris")
    local suffix = string_match(ch, "%-%s*(.+)$")
    if not suffix then return nil end
    suffix = string_match(suffix, "^%s*(.-)%s*$")
    if not suffix or suffix == "" then return nil end
    local lower = (QB.Normalize and QB.Normalize.Utf8Fold and QB.Normalize.Utf8Fold(suffix)) or string_lower(suffix)
    for i = 1, #NON_ZONE_CHANNEL_PATTERNS do
        if lower:find(NON_ZONE_CHANNEL_PATTERNS[i]) then
            return nil
        end
    end
    return SafeAPI.ShortenZoneName(suffix)
end

function SafeAPI.GetSenderZone(senderKey)
    if not senderKey then return nil end
    return senderZones[senderKey]
end

function SafeAPI.WhoPlayer(sender)
    local target = SafeAPI.ShortName(sender) or SafeAPI.PlainStr(sender)
    if not target then return end
    local query = 'n-"' .. target .. '"'
    local fl = _G.C_FriendList
    if fl and type(fl.SendWho) == "function" then
        pcall(fl.SendWho, query)
    elseif type(_G.SendWho) == "function" then
        pcall(_G.SendWho, query)
    end
end

function SafeAPI.RefreshSelf()
    local me = SafeAPI.GetPlayerName()
    playerSelfKey = me and string_lower(me) or nil
end

function SafeAPI.RefreshGroupCache()
    wipe(exemptGroup)
    if type(_G.IsInRaid) == "function" and _G.IsInRaid() then
        local n = (type(_G.GetNumGroupMembers) == "function" and _G.GetNumGroupMembers()) or 0
        for i = 1, n do
            local ok, unitName = pcall(_G.UnitName, "raid" .. i)
            if ok then
                local k = SafeAPI.SenderKey(unitName)
                if k then exemptGroup[k] = true end
            end
        end
    elseif type(_G.IsInGroup) == "function" and _G.IsInGroup() then
        for i = 1, 4 do
            local ok, unitName = pcall(_G.UnitName, "party" .. i)
            if ok then
                local k = SafeAPI.SenderKey(unitName)
                if k then exemptGroup[k] = true end
            end
        end
    end
end

function SafeAPI.RefreshGuildCache()
    wipe(exemptGuild)
    if type(_G.IsInGuild) ~= "function" or not _G.IsInGuild() then return end
    if type(_G.GetNumGuildMembers) ~= "function" or type(_G.GetGuildRosterInfo) ~= "function" then return end
    local okN, total = pcall(_G.GetNumGuildMembers)
    if not okN then return end
    total = SafeAPI.PlainNum(total) or 0
    for i = 1, total do
        local ok, fullName, _, _, _, _, zone, _, _, isOnline = pcall(_G.GetGuildRosterInfo, i)
        if ok then
            local k = SafeAPI.SenderKey(fullName)
            if k then
                exemptGuild[k] = true
                if not SafeAPI.IsSecret(isOnline) and isOnline then
                    local z = SafeAPI.ShortenZoneName(zone)
                    if z then senderZones[k] = z end
                end
            end
        end
    end
end

function SafeAPI.RefreshFriendCache()
    wipe(exemptFriends)
    local fl = _G.C_FriendList
    if fl and type(fl.GetNumFriends) == "function" and type(fl.GetFriendInfoByIndex) == "function" then
        local okN, count = pcall(fl.GetNumFriends)
        count = (okN and SafeAPI.PlainNum(count)) or 0
        for i = 1, count do
            local ok, info = pcall(fl.GetFriendInfoByIndex, i)
            if ok and type(info) == "table" then
                local k = SafeAPI.SenderKey(info.name)
                if k then
                    exemptFriends[k] = true
                    if not SafeAPI.IsSecret(info.connected) and info.connected then
                        local z = SafeAPI.ShortenZoneName(info.area)
                        if z then senderZones[k] = z end
                    end
                end
            end
        end
    end
end

function SafeAPI.RefreshWhoCache()
    local fl = _G.C_FriendList
    if not fl or type(fl.GetNumWhoResults) ~= "function" or type(fl.GetWhoInfo) ~= "function" then
        return 0
    end
    local okN, count = pcall(fl.GetNumWhoResults)
    count = (okN and SafeAPI.PlainNum(count)) or 0
    local updated = 0
    for i = 1, count do
        local ok, info = pcall(fl.GetWhoInfo, i)
        if ok and type(info) == "table" then
            local k = SafeAPI.SenderKey(info.fullName)
            local z = SafeAPI.ShortenZoneName(info.area)
            if k and z then
                senderZones[k] = z
                updated = updated + 1
            end
        end
    end
    return updated
end

function SafeAPI.RefreshAllRosters()
    SafeAPI.RefreshSelf()
    SafeAPI.RefreshGroupCache()
    SafeAPI.RefreshGuildCache()
    SafeAPI.RefreshFriendCache()
end

function SafeAPI.IsExemptSender(sender)
    local key = SafeAPI.SenderKey(sender)
    if not key then return false end
    if playerSelfKey and key == playerSelfKey then return true end
    local db = QB.db
    if not db then return false end
    if db.exemptGroup and exemptGroup[key] then return true end
    if db.exemptGuild and exemptGuild[key] then return true end
    if db.exemptFriends and exemptFriends[key] then return true end
    return false
end

---------------------------------------------------------------------------
-- Raid Lockout Cache (GetSavedInstanceInfo)
---------------------------------------------------------------------------

local savedInstances = {} -- normalized lowercase instance name -> true

function SafeAPI.RefreshSavedInstances()
    wipe(savedInstances)
    if type(_G.GetNumSavedInstances) ~= "function" or type(_G.GetSavedInstanceInfo) ~= "function" then
        return
    end
    local okN, count = pcall(_G.GetNumSavedInstances)
    count = (okN and SafeAPI.PlainNum(count)) or 0
    for i = 1, count do
        local ok, name, _, reset, _, locked = pcall(_G.GetSavedInstanceInfo, i)
        if ok then
            local n = SafeAPI.PlainStr(name)
            local r = SafeAPI.PlainNum(reset) or 0
            local l = (not SafeAPI.IsSecret(locked)) and locked
            if n and (l or r > 0) then
                local norm = string_lower(string_gsub(n, "[^%w%s]", ""))
                savedInstances[norm] = true
            end
        end
    end
end

function SafeAPI.IsInstanceSaved(instanceName)
    if not instanceName then return false end
    local norm = string_lower(string_gsub(instanceName, "[^%w%s]", ""))
    if savedInstances[norm] then return true end
    for saved in pairs(savedInstances) do
        if saved:find(norm, 1, true) or norm:find(saved, 1, true) then
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- SavedVariables Defaults
---------------------------------------------------------------------------

QB.DEFAULTS = {
    version = 3,
    paused = false,
    dedupeCooldown = 600,          -- 10 minutes
    semanticThreshold = 0.86,      -- 24d embedding cosine similarity threshold
    jaccardThreshold = 0.78,       -- token overlap threshold
    minDedupeChars = 16,           -- exempt short casual replies
    listingTTL = 720,              -- 12 minutes before pruning
    listingDimAge = 300,           -- 5 minutes before visual dim
    deltaBypass = true,            -- allow LF1M / last spot urgent updates through
    crossAltDedupe = true,         -- group multi-alt syndicate ads
    crossAltWindow = 90,           -- seconds for cross-alt dedupe
    exemptGroup = true,
    exemptGuild = false,           -- /g is never hooked; don't exempt guildmates' Trade spam by default
    exemptFriends = true,
    channels = {
        CHANNEL = true,
        YELL = true,
        SAY = false,               -- off by default so local RP/chat stays untouched
    },
    -- Per-tab chat policies: "DEDUPE" | "BOARD_ONLY" | "ALWAYS_SHOW" (Other never uses BOARD_ONLY)
    policies = {
        trade       = "DEDUPE",
        summons     = "DEDUPE",
        mage        = "DEDUPE",
        professions = "DEDUPE",
        guilds      = "DEDUPE",
        other       = "DEDUPE",
    },
    favorites = {},
    muted = {},                    -- permanent local mute: [senderKey] = { name = ..., added = epoch }
    userWeights = {},              -- online personal classifier adjustments: [catId] = { [feat] = delta }
    watchlist = {
        -- Example disabled starter rule so user sees how Watchlist works
        { id = "starter_crusader", enabled = false, label = "Crusader Enchant", category = "enchanting", text = "crusader", exclude = "", sound = true },
    },
    watchlistSound = true,
    captureSamples = false,        -- optional passive logger for Tools/train_model.py
    capturedSamples = {},
    minimap = { hide = true, angle = 2.35 },
    window = { point = "CENTER", x = 0, y = 40, width = 820, height = 520 },
    toastPos = { point = "TOP", x = 0, y = -110 },
}

local function CopyDefaults(dst, src)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            if k == "watchlist" or k == "capturedSamples" or k == "favorites" or k == "muted" or k == "userWeights" then
                if dst[k] == nil then
                    dst[k] = CopyDefaults({}, v)
                end
            else
                dst[k] = CopyDefaults(dst[k], v)
            end
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function SafeAPI.InitDB()
    if type(_G.QuietBoardDB) ~= "table" then
        _G.QuietBoardDB = {}
    end
    local prevVer = tonumber(_G.QuietBoardDB.version) or 0
    -- Snapshot legacy policy values BEFORE CopyDefaults mutates the table in-place
    local prevPol = type(_G.QuietBoardDB.policies) == "table" and _G.QuietBoardDB.policies or nil
    local oldHasMage = prevPol and prevPol.mage ~= nil or false
    local oldHasProf = prevPol and prevPol.professions ~= nil or false
    local oldSummons = prevPol and prevPol.summons or nil
    local oldProf = prevPol and (prevPol.enchanting or prevPol.crafting or prevPol.lockboxes) or nil

    QB.db = CopyDefaults(_G.QuietBoardDB, QB.DEFAULTS)
    if prevVer > 0 and prevVer < 2 then
        QB.db.exemptGuild = false
    end
    if prevVer > 0 and prevVer < 3 then
        local pol = QB.db.policies
        if not oldHasMage and oldSummons ~= nil then
            pol.mage = oldSummons
        end
        if not oldHasProf and oldProf ~= nil then
            pol.professions = oldProf
        end
        for _, legacy in ipairs({ "raids", "dungeons", "pvp", "services", "enchanting", "lockboxes", "crafting", "buffs" }) do
            pol[legacy] = nil
        end
    end
    if QB.db.policies and QB.db.policies.other == "BOARD_ONLY" then
        QB.db.policies.other = "DEDUPE"
    end
    QB.db.version = 3
    return QB.db
end
