local _, QB = ...

local Normalize = {}
QB.Normalize = Normalize

local string_lower  = string.lower
local string_gsub   = string.gsub
local string_gmatch = string.gmatch
local string_match  = string.match
local string_find   = string.find
local string_sub    = string.sub
local table_insert  = table.insert
local table_concat  = table.concat
local table_sort    = table.sort

---------------------------------------------------------------------------
-- Raid icon / escape code cleanup while extracting typed WoW hyperlinks
---------------------------------------------------------------------------

local RAID_ICON_WORDS = {
    star = true, circle = true, diamond = true, triangle = true,
    moon = true, square = true, cross = true, skull = true,
    rt1 = true, rt2 = true, rt3 = true, rt4 = true,
    rt5 = true, rt6 = true, rt7 = true, rt8 = true,
}

-- Extract hyperlinks and return:
--   plainText: human-readable text with [Link Name] kept
--   linkInfo:  { count, hasItem, hasEnchant, hasSpell, hasQuest, ids = {}, names = {} }
function Normalize.ExtractHyperlinks(raw)
    local linkInfo = {
        count = 0,
        hasItem = false,
        hasEnchant = false,
        hasSpell = false,
        hasQuest = false,
        ids = {},
        names = {},
    }
    if not raw or raw == "" then
        return "", linkInfo
    end

    -- Match full WoW hyperlink: |cAARRGGBB|Htype:id:...|h[Display]|h|r  or |Htype:id...|h[Display]|h
    local text = string_gsub(raw, "|H([^|]+)|h([^|]*)|h", function(linkData, display)
        linkInfo.count = linkInfo.count + 1
        local ltype, lid = string_match(linkData, "^(%a+):(%d+)")
        if ltype then
            ltype = string_lower(ltype)
            if ltype == "item" then
                linkInfo.hasItem = true
            elseif ltype == "enchant" then
                linkInfo.hasEnchant = true
            elseif ltype == "spell" or ltype == "trade" then
                linkInfo.hasSpell = true
            elseif ltype == "quest" then
                linkInfo.hasQuest = true
            end
            if lid then
                table_insert(linkInfo.ids, ltype .. ":" .. lid)
            end
        end
        local cleanDisp = string_gsub(display or "", "[%[%]]", "")
        if cleanDisp ~= "" then
            table_insert(linkInfo.names, string_lower(cleanDisp))
        end
        return " " .. cleanDisp .. " "
    end)

    -- Strip color codes & texture escapes
    text = string_gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string_gsub(text, "|r", "")
    text = string_gsub(text, "|T[^|]*|t", " ")
    text = string_gsub(text, "|A[^|]*|a", " ")

    -- Strip raid icons like {star}, {rt1}, {skull}
    text = string_gsub(text, "{(%a+%d?)}", function(w)
        if RAID_ICON_WORDS[string_lower(w)] then
            return " "
        end
        return "{" .. w .. "}"
    end)

    return text, linkInfo
end

---------------------------------------------------------------------------
-- Syntactic primitive extractors
---------------------------------------------------------------------------

local NON_GUILD_AD_WORDS = {
    summon = true, summons = true, summ = true, summs = true,
    portal = true, portals = true, port = true, ports = true,
    wts = true, wtb = true, wtt = true, lfm = true, lfg = true, lfw = true,
    enchant = true, enchanting = true, lockbox = true, lockboxes = true,
    boost = true, boosts = true, layer = true, inv = true, auto = true,
}

function Normalize.ExtractGuildTag(text)
    if not text then return nil end
    -- Require multi-letter alphabetic start so MS>OS or <3 doesn't match
    for candidate in string_gmatch(text, "<([A-Za-z][A-Za-z0-9 '%-][A-Za-z0-9 '%-]-)>") do
        local trimmed = string_match(candidate, "^%s*(.-)%s*$")
        if trimmed and #trimmed >= 2 and #trimmed <= 30 then
            local lower = string_lower(trimmed)
            -- Guard against common non-guild angle phrases and summon/trade bots like <SUMMON TANARIS 2G>
            local rejected = (lower == "ms" or lower == "os" or lower == "hr" or lower == "sr")
                or (string_find(lower, "%d+%s*g%f[%W]") ~= nil)
                or (string_find(lower, "%d+%s*gold") ~= nil)
            if not rejected then
                for w in string_gmatch(lower, "[%w]+") do
                    if NON_GUILD_AD_WORDS[w] then
                        rejected = true
                        break
                    end
                end
            end
            if not rejected then
                return trimmed
            end
        end
    end
    return nil
end

function Normalize.HasGoldFee(lower)
    if string_find(lower, "%f[%d]%d+%s*g%f[%W]") then return true end
    if string_find(lower, "%f[%d]%d+%s*gold%f[%W]") then return true end
    if string_find(lower, "%f[%w]fee%f[%W]") then return true end
    if string_find(lower, "%f[%w]per%s+run%f[%W]") then return true end
    if string_find(lower, "/run%f[%W]") then return true end
    if string_find(lower, "%f[%w]for%s+hire%f[%W]") then return true end
    if string_find(lower, "%f[%w]unneeded%f[%W]") then return true end
    if string_find(lower, "%f[%w]greed%s+loot%f[%W]") then return true end
    if string_find(lower, "%f[%w]1st%s+orb%f[%W]") or string_find(lower, "%f[%w]first%s+orb%f[%W]") then return true end
    return false
end

function Normalize.ExtractUrgentSlot(lower)
    if string_find(lower, "%f[%w]lf1m%f[%W]") then return true, "LF1M" end
    if string_find(lower, "%f[%w]last%s+spot%f[%W]") then return true, "Last Spot" end
    if string_find(lower, "%f[%w]1%s+spot%f[%W]") then return true, "1 Spot" end
    if string_find(lower, "%f[%w]pulling%s+now%f[%W]") or string_find(lower, "%f[%w]ready%s+to%s+pull%f[%W]") then
        return true, "Pulling"
    end
    if string_find(lower, "%f[%w]summons?%s+ready%f[%W]") then return true, "Summons Ready" end
    return false, nil
end

function Normalize.ExtractLootRules(lower)
    local rules = {}
    local seen = {}
    local function add(key, label)
        if not seen[key] then
            seen[key] = true
            table_insert(rules, { key = key, label = label })
        end
    end
    local srCount = string_match(lower, "%f[%w](%d+)%s*sr%f[%W]")
    if srCount then
        add("sr", srCount .. "SR")
    elseif string_find(lower, "%f[%w]sr%f[%W]") or string_find(lower, "soft%s*res") then
        add("sr", "SR")
    end
    if string_find(lower, "ms%s*[>/>]%s*os") or string_find(lower, "%f[%w]msos%f[%W]") then
        add("msos", "MS>OS")
    end
    if string_find(lower, "%f[%w]hr%f[%W]") or string_find(lower, "hard%s*res") or string_find(lower, "%f[%w]res%f[%W]") then
        add("hr", "HR")
    end
    if string_find(lower, "%f[%w]gdkp%f[%W]") then
        add("gdkp", "GDKP")
    end
    if string_find(lower, "%f[%w]lc%f[%W]") or string_find(lower, "loot%s*council") then
        add("lc", "LC")
    end
    return rules
end

function Normalize.HasSchedule(lower)
    if string_find(lower, "%d%d?:?%d?%d?%s*[ap]m") then return true end
    if string_find(lower, "%f[%w]%d%d?:%d%d%s*st%f[%W]") then return true end
    if string_find(lower, "%f[%w]server%s+time%f[%W]") then return true end
    local days = { "mon", "tue", "tues", "wed", "thu", "thur", "thurs", "fri", "sat", "sun" }
    local dayHits = 0
    for i = 1, #days do
        if string_find(lower, "%f[%w]" .. days[i] .. "%f[%W]") then
            dayHits = dayHits + 1
            if dayHits >= 2 then return true end
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Tokenization, n-grams, and canonical dedupe hashing
---------------------------------------------------------------------------

-- Fast 32-bit FNV-1a hash in pure Lua 5.1 (no bitlib dependency)
function Normalize.Hash32(str)
    local h = 2166136261
    for i = 1, #str do
        local b = string.byte(str, i)
        -- XOR approximation / polynomial mixing safe for Lua 5.1 double precision
        h = (h * 16777619 + b) % 4294967296
    end
    return h
end

function Normalize.CleanForDedupe(plainText, linkInfo)
    local s = string_lower(plainText or "")
    -- Collapse repeated exclamation/punctuation/spam fillers
    s = string_gsub(s, "([a-z])%1%1+", "%1%1") -- "wts!!!!" / "summmmm" -> "summ"
    s = string_gsub(s, "[^%w%s]", " ")
    s = string_gsub(s, "%s+", " ")
    s = string_match(s, "^%s*(.-)%s*$") or ""
    local nonLinkLen = #s
    -- Append sorted hyperlink IDs so linking different items produces distinct hashes
    if linkInfo and #linkInfo.ids > 0 then
        local idsCopy = {}
        for i = 1, #linkInfo.ids do idsCopy[i] = linkInfo.ids[i] end
        table_sort(idsCopy)
        s = s .. " |" .. table_concat(idsCopy, ",")
    end
    return s, nonLinkLen
end

-- Extract word unigrams, bigrams, and bounded char 3-grams for semantic scoring
function Normalize.Tokenize(cleanText)
    local tokens = {}
    local tokenSet = {}
    local bigrams = {}
    local charGrams = {}
    local charSet = {}

    -- Ignore appended link id suffix for text tokenization
    local body = string_match(cleanText, "^([^|]+)") or cleanText
    for w in string_gmatch(body, "[%w]+") do
        if #w >= 1 then
            table_insert(tokens, w)
            tokenSet[w] = true
        end
    end

    -- Word bigrams
    for i = 1, #tokens - 1 do
        local bg = tokens[i] .. "_" .. tokens[i + 1]
        table_insert(bigrams, bg)
    end

    -- Bounded char 3-grams on words >= 4 chars (catches typos like enchnter, barow, nyxia)
    local gramCount = 0
    for i = 1, #tokens do
        local w = tokens[i]
        local len = #w
        if len >= 4 and len <= 16 and not string_match(w, "^%d+$") then
            for j = 1, len - 2 do
                local g = "#" .. string_sub(w, j, j + 2)
                if not charSet[g] then
                    charSet[g] = true
                    gramCount = gramCount + 1
                    charGrams[gramCount] = g
                    if gramCount >= 48 then break end
                end
            end
        end
        if gramCount >= 48 then break end
    end

    return tokens, tokenSet, bigrams, charGrams
end

function Normalize.Jaccard(setA, setB)
    if not setA or not setB then return 0 end
    local inter, union = 0, 0
    for k in pairs(setA) do
        union = union + 1
        if setB[k] then inter = inter + 1 end
    end
    for k in pairs(setB) do
        if not setA[k] then union = union + 1 end
    end
    if union == 0 then return 0 end
    return inter / union
end

---------------------------------------------------------------------------
-- Full message analysis bundle passed to Classifier & Deduper
---------------------------------------------------------------------------

function Normalize.Analyze(rawText, sender, channelBase, guid, overrideClass)
    local plainText, linkInfo = Normalize.ExtractHyperlinks(rawText)
    local lower = string_lower(plainText)
    local cleanText, nonLinkLen = Normalize.CleanForDedupe(plainText, linkInfo)
    local tokens, tokenSet, bigrams, charGrams = Normalize.Tokenize(cleanText)

    local guildTag = Normalize.ExtractGuildTag(plainText)
    local hasGold = Normalize.HasGoldFee(lower)
    local isUrgent, urgentLabel = Normalize.ExtractUrgentSlot(lower)
    local lootRules = Normalize.ExtractLootRules(lower)
    local hasSchedule = Normalize.HasSchedule(lower)
    local senderClass = overrideClass or QB.SafeAPI.GetClassFromGUID(guid)

    local chanLower = string_lower(channelBase or "")
    local isLFM = (string_find(lower, "%f[%w]lf%d*m%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]lfg%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]need%s+%d*%s*tanks?%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]need%s+%d*%s*heals?%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]need%s+%d*%s*dps%f[%W]") ~= nil)

    -- Structured semantic feature flags fed directly into linear classifier
    local structFeats = {}
    -- Detect Forever/Classic trade shorthand: "B> Item 400g" (WTB), "S> Item" (WTS),
    -- and common spaced typing slips like "WT S[Item]" / "WT B" / "LF W" / "LF M"
    local hasBShort = string_find(lower, "^%s*b%s*>") ~= nil or string_find(lower, "%s+b%s*>") ~= nil
        or string_find(lower, "%f[%w]wt%s+b%f[%W]") ~= nil
    local hasSShort = string_find(lower, "^%s*s%s*>") ~= nil or string_find(lower, "%s+s%s*>") ~= nil
        or string_find(lower, "%f[%w]wt%s+s%f[%W]") ~= nil
    local hasTShort = string_find(lower, "%f[%w]wt%s+t%f[%W]") ~= nil
    local hasLFWShort = string_find(lower, "%f[%w]lf%s+w%f[%W]") ~= nil
    local hasLFMShort = string_find(lower, "%f[%w]lf%s+m%f[%W]") ~= nil
    if hasBShort then
        structFeats["__wtb_short"] = true
        if not tokenSet["wtb"] then
            tokenSet["wtb"] = true
            table_insert(tokens, "wtb")
        end
    end
    if hasSShort then
        structFeats["__wts_short"] = true
        if not tokenSet["wts"] then
            tokenSet["wts"] = true
            table_insert(tokens, "wts")
        end
    end
    if hasTShort and not tokenSet["wtt"] then
        tokenSet["wtt"] = true
        table_insert(tokens, "wtt")
    end
    if hasLFWShort and not tokenSet["lfw"] then
        tokenSet["lfw"] = true
        table_insert(tokens, "lfw")
    end
    if hasLFMShort then
        isLFM = true
        if not tokenSet["lfm"] then
            tokenSet["lfm"] = true
            table_insert(tokens, "lfm")
        end
    end

    -- Ad-vs-Conversation signals (protects normal questions/chatter in Silence mode)
    local trimmedPlain = string_match(plainText or "", "^%s*(.-)%s*$") or ""
    if string_sub(trimmedPlain, -1) == "?" then
        structFeats["__ends_question"] = true
    end
    if hasBShort or hasSShort or hasTShort or hasLFWShort or isLFM
        or string_find(lower, "%f[%w]wts%f[%W]")
        or string_find(lower, "%f[%w]wtb%f[%W]")
        or string_find(lower, "%f[%w]wtt%f[%W]")
        or string_find(lower, "%f[%w]lfw%f[%W]")
        or string_find(lower, "%f[%w]lf%s+")
        or string_find(lower, "%f[%w]looking%s+for%s+more%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+members%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+raiders%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+players%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+a?n?%s*enchanter%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+a?n?%s*rogue%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+a?n?%s*lockpicker%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+a?n?%s*crafter%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+a?n?%s*summon")
        or string_find(lower, "%f[%w]looking%s+for%s+a?n?%s*portal")
        or string_find(lower, "%f[%w]for%s+hire%f[%W]")
        or string_find(lower, "%f[%w]recruiting%f[%W]") then
        structFeats["__has_ad_prefix"] = true
    end
    if string_find(lower, "^%s*need%s+") then
        structFeats["__starts_need"] = true
    end
    -- Profession / enchant menu lists: >= 2 "+N" stat values (e.g. "+4 Stats, +15 Agi") or >= 2 "/" or "|" list dividers
    local plusCount = 0
    for _ in string_gmatch(lower, "%+%s*%d+") do
        plusCount = plusCount + 1
        if plusCount >= 2 then break end
    end
    local sepCount = 0
    for _ in string_gmatch(plainText or "", "[/|]") do
        sepCount = sepCount + 1
        if sepCount >= 2 then break end
    end
    if plusCount >= 2 or sepCount >= 2 then
        structFeats["__has_menu_list"] = true
    end
    -- City/hub location callout typical of enchanters, lockpickers, crafters, summoners ("@ SW", "in Stormwind", "SW AH")
    if string_find(plainText or "", "%s@%s*")
        or string_find(lower, "%f[%w]in%s+sw%f[%W]")
        or string_find(lower, "%f[%w]in%s+if%f[%W]")
        or string_find(lower, "%f[%w]in%s+org%f[%W]")
        or string_find(lower, "%f[%w]in%s+uc%f[%W]")
        or string_find(lower, "%f[%w]in%s+tb%f[%W]")
        or string_find(lower, "%f[%w]in%s+darn%f[%W]")
        or string_find(lower, "%f[%w]in%s+stormwind%f[%W]")
        or string_find(lower, "%f[%w]in%s+ironforge%f[%W]")
        or string_find(lower, "%f[%w]in%s+orgrimmar%f[%W]")
        or string_find(lower, "%f[%w]in%s+undercity%f[%W]")
        or string_find(lower, "%f[%w]in%s+darnassus%f[%W]")
        or string_find(lower, "%f[%w]sw%s+ah%f[%W]")
        or string_find(lower, "%f[%w]sw%s+bank%f[%W]")
        or string_find(lower, "%f[%w]if%s+ah%f[%W]")
        or string_find(lower, "%f[%w]if%s+bridge%f[%W]")
        or string_find(lower, "%f[%w]org%s+ah%f[%W]")
        or string_find(lower, "%f[%w]org%s+bank%f[%W]")
        or string_find(lower, "%f[%w]stormwind%s+ah%f[%W]")
        or string_find(lower, "%f[%w]stormwind%s+bank%f[%W]")
        or string_find(lower, "%f[%w]ironforge%s+ah%f[%W]")
        or string_find(lower, "%f[%w]ironforge%s+bridge%f[%W]") then
        structFeats["__has_city_loc"] = true
    end
    if string_find(lower, "%f[%w]anyone%s+have%s+") or string_find(lower, "%f[%w]anyone%s+can%s+do%s+")
        or string_find(lower, "%f[%w]anyone%s+doing%s+") or string_find(lower, "%f[%w]any%s+enchanters?%f[%W]") then
        if string_find(lower, "%f[%w]enchant") or string_find(lower, "%f[%w]ench%f[%W]")
            or string_find(lower, "%f[%w]crusader%f[%W]") or string_find(lower, "%f[%w]spellpower%f[%W]")
            or string_find(lower, "%f[%w]lockpick") or string_find(lower, "%f[%w]portal%f[%W]")
            or string_find(lower, "%f[%w]summon") then
            structFeats["__seek_service_cta"] = true
        end
    end
    if string_find(lower, "%f[%w]need%s+a%s+guild%f[%W]")
        or string_find(lower, "%f[%w]looking%s+for%s+a%s+guild%f[%W]")
        or string_find(lower, "%f[%w]lf%s+a?%s*guild%f[%W]")
        or string_find(lower, "%f[%w]need%s+a%s+home%f[%W]") then
        structFeats["__guild_recruit_cta"] = true
    end
    if string_find(lower, "/w%f[%W]")
        or string_find(lower, "%f[%w]pst%f[%W]")
        or string_find(lower, "%f[%w]whisper%f[%W]")
        or string_find(lower, "%f[%w]whisp%f[%W]")
        or string_find(lower, "%f[%w]inv%f[%W]")
        or string_find(lower, "%f[%w]pm%s+me%f[%W]")
        or string_find(lower, "%f[%w]msg%s+me%f[%W]")
        or string_find(lower, "%f[%w]msg%s+for%f[%W]")
        or string_find(lower, "%f[%w]message%s+me%f[%W]")
        or string_find(lower, "%f[%w]message%s+for%f[%W]")
        or string_find(lower, "%f[%w]for%s+more%s+info")
        or string_find(lower, "%f[%w]for%s+info%f[%W]") then
        structFeats["__has_whisper_cta"] = true
    end
    if hasGold
        or string_find(lower, "%f[%w]tips?%f[%W]")
        or string_find(lower, "%f[%w]free%f[%W]")
        or string_find(lower, "%f[%w]cod%f[%W]") then
        structFeats["__has_price_or_tip"] = true
    end

    if senderClass then structFeats["__class_" .. string_lower(senderClass)] = true end
    if guildTag then structFeats["__guild_tag"] = true end
    if hasGold then structFeats["__has_gold"] = true end
    if isLFM then structFeats["__is_lfm"] = true end
    if hasSchedule then structFeats["__has_schedule"] = true end
    if #lootRules > 0 then structFeats["__has_loot_rule"] = true end
    if linkInfo.hasEnchant then structFeats["__link_enchant"] = true end
    if linkInfo.hasSpell then structFeats["__link_spell"] = true end
    if linkInfo.hasItem then structFeats["__link_item"] = true end
    if linkInfo.hasQuest then structFeats["__link_quest"] = true end
    if chanLower:find("trade", 1, true) then structFeats["__chan_trade"] = true end
    if chanLower:find("service", 1, true) then structFeats["__chan_services"] = true end
    if chanLower:find("lookingforgroup", 1, true) or chanLower == "lfg" then structFeats["__chan_lfg"] = true end

    return {
        rawText = rawText,
        plainText = plainText,
        lower = lower,
        cleanText = cleanText,
        nonLinkLen = nonLinkLen,
        hash = Normalize.Hash32(cleanText),
        tokens = tokens,
        tokenSet = tokenSet,
        bigrams = bigrams,
        charGrams = charGrams,
        linkInfo = linkInfo,
        guildTag = guildTag,
        hasGold = hasGold,
        isUrgent = isUrgent,
        urgentLabel = urgentLabel,
        lootRules = lootRules,
        hasSchedule = hasSchedule,
        isLFM = isLFM,
        senderClass = senderClass,
        channelBase = channelBase or "Channel",
        structFeats = structFeats,
    }
end
