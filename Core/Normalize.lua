local _, QB = ...

local Normalize = {}
QB.Normalize = Normalize

local string_lower  = string.lower
local string_gsub   = string.gsub
local string_gmatch = string.gmatch
local string_match  = string.match
local string_find   = string.find
local string_sub    = string.sub
local string_byte   = string.byte
local string_char   = string.char
local table_insert  = table.insert
local table_concat  = table.concat
local table_sort    = table.sort

---------------------------------------------------------------------------
-- Pure Lua 5.1 UTF-8 Folding (Latin accents, Cyrillic case, CJK punctuation)
---------------------------------------------------------------------------

local LATIN_C3_FOLD = {
    [0x80]="a",[0x81]="a",[0x82]="a",[0x83]="a",[0x84]="a",[0x85]="a",[0x86]="ae",
    [0x87]="c",[0x88]="e",[0x89]="e",[0x8A]="e",[0x8B]="e",
    [0x8C]="i",[0x8D]="i",[0x8E]="i",[0x8F]="i",[0x91]="n",
    [0x92]="o",[0x93]="o",[0x94]="o",[0x95]="o",[0x96]="o",[0x98]="o",
    [0x99]="u",[0x9A]="u",[0x9B]="u",[0x9C]="u",[0x9D]="y",[0x9F]="ss",
    [0xA0]="a",[0xA1]="a",[0xA2]="a",[0xA3]="a",[0xA4]="a",[0xA5]="a",[0xA6]="ae",
    [0xA7]="c",[0xA8]="e",[0xA9]="e",[0xAA]="e",[0xAB]="e",
    [0xAC]="i",[0xAD]="i",[0xAE]="i",[0xAF]="i",[0xB1]="n",
    [0xB2]="o",[0xB3]="o",[0xB4]="o",[0xB5]="o",[0xB6]="o",[0xB8]="o",
    [0xB9]="u",[0xBA]="u",[0xBB]="u",[0xBC]="u",[0xBD]="y",[0xBF]="y",
}

local function Utf8CharBytes(b)
    if b < 0x80 then return 1
    elseif b >= 0xC0 and b < 0xE0 then return 2
    elseif b >= 0xE0 and b < 0xF0 then return 3
    elseif b >= 0xF0 and b < 0xF8 then return 4
    end
    return 1
end

function Normalize.Utf8Fold(str)
    if not str or str == "" then return "" end
    -- Fast path for pure ASCII strings (zero overhead on English chat)
    if not string_find(str, "[\128-\255]") then
        return string_lower(str)
    end
    local out = {}
    local n = #str
    local i = 1
    local k = 0
    while i <= n do
        local b = string_byte(str, i)
        if b < 0x80 then
            k = k + 1
            if b >= 65 and b <= 90 then
                out[k] = string_char(b + 32)
            else
                out[k] = string_sub(str, i, i)
            end
            i = i + 1
        elseif b == 0xC3 and i + 1 <= n then
            local b2 = string_byte(str, i + 1)
            k = k + 1
            out[k] = LATIN_C3_FOLD[b2] or string_sub(str, i, i + 1)
            i = i + 2
        elseif b == 0xC5 and i + 1 <= n then
            local b2 = string_byte(str, i + 1)
            k = k + 1
            if b2 == 0x92 or b2 == 0x93 then out[k] = "oe"
            elseif b2 == 0xB8 then out[k] = "y"
            else out[k] = string_sub(str, i, i + 1) end
            i = i + 2
        elseif b == 0xC2 and i + 1 <= n then
            local b2 = string_byte(str, i + 1)
            k = k + 1
            if b2 == 0xBF then out[k] = "?"
            elseif b2 == 0xA1 then out[k] = "!"
            elseif b2 == 0xA0 then out[k] = " "
            else out[k] = string_sub(str, i, i + 1) end
            i = i + 2
        elseif b == 0xD0 and i + 1 <= n then
            local b2 = string_byte(str, i + 1)
            k = k + 1
            if b2 == 0x81 then
                out[k] = "\208\181" -- Ё -> е
            elseif b2 >= 0x90 and b2 <= 0x9F then
                out[k] = "\208" .. string_char(b2 + 32) -- А-П -> а-п
            elseif b2 >= 0xA0 and b2 <= 0xAF then
                out[k] = "\209" .. string_char(b2 - 32) -- Р-Я -> р-я
            else
                out[k] = string_sub(str, i, i + 1)
            end
            i = i + 2
        elseif b == 0xD1 and i + 1 <= n then
            local b2 = string_byte(str, i + 1)
            k = k + 1
            if b2 == 0x91 then
                out[k] = "\208\181" -- ё -> е
            else
                out[k] = string_sub(str, i, i + 1)
            end
            i = i + 2
        elseif b == 0xE2 and i + 2 <= n then
            local b2, b3 = string_byte(str, i + 1, i + 2)
            k = k + 1
            if b2 == 0x80 and (b3 == 0x98 or b3 == 0x99) then
                out[k] = "'"
            elseif b2 == 0x80 and (b3 == 0x93 or b3 == 0x94 or b3 == 0xA2 or b3 == 0xA6) then
                out[k] = " "
            else
                out[k] = string_sub(str, i, i + 2)
            end
            i = i + 3
        elseif b == 0xE3 and i + 2 <= n then
            local b2, b3 = string_byte(str, i + 1, i + 2)
            k = k + 1
            if b2 == 0x80 and b3 >= 0x80 and b3 <= 0x9F then
                out[k] = " " -- CJK punctuation/brackets
            else
                out[k] = string_sub(str, i, i + 2)
            end
            i = i + 3
        elseif b == 0xEF and i + 2 <= n then
            local b2, b3 = string_byte(str, i + 1, i + 2)
            k = k + 1
            if b2 == 0xBC and b3 == 0x9F then out[k] = "?"
            elseif b2 == 0xBC and b3 == 0x81 then out[k] = "!"
            elseif b2 == 0xBC and b3 == 0x8B then out[k] = "+"
            elseif b2 == 0xBC and (b3 == 0x88 or b3 == 0x89 or b3 == 0x8C or b3 == 0x8E or b3 == 0x9A or b3 == 0xBB or b3 == 0xBD) then
                out[k] = " "
            else
                out[k] = string_sub(str, i, i + 2)
            end
            i = i + 3
        else
            local step = Utf8CharBytes(b)
            local stop = i + step - 1
            if stop > n then stop = n end
            k = k + 1
            out[k] = string_sub(str, i, stop)
            i = stop + 1
        end
    end
    return table_concat(out)
end

-- Returns codepoint count and effective dedupe length (weights dense CJK glyphs higher)
function Normalize.Utf8Measure(str)
    if not str or str == "" then return 0, 0 end
    if not string_find(str, "[\128-\255]") then
        return #str, #str
    end
    local n = #str
    local i = 1
    local chars = 0
    local eff = 0
    while i <= n do
        local b = string_byte(str, i)
        local step = Utf8CharBytes(b)
        chars = chars + 1
        if step == 3 and b >= 0xE4 and b <= 0xED then
            eff = eff + 2.5 -- CJK/Hangul glyphs carry ~2.5x density vs Latin letters
        else
            eff = eff + 1
        end
        i = i + step
    end
    return chars, math.floor(eff + 0.5)
end

---------------------------------------------------------------------------
-- Raid icon / escape code cleanup while extracting typed WoW hyperlinks
---------------------------------------------------------------------------

local RAID_ICON_WORDS = {
    star = true, circle = true, diamond = true, triangle = true,
    moon = true, square = true, cross = true, skull = true,
    rt1 = true, rt2 = true, rt3 = true, rt4 = true,
    rt5 = true, rt6 = true, rt7 = true, rt8 = true,
}

-- Language-agnostic Classic/Forever Profession Trade Link Spell IDs
local ENCHANTING_TRADE_IDS = {
    ["7411"] = true, ["7412"] = true, ["7413"] = true, ["13920"] = true, ["28029"] = true,
}
local CRAFTING_TRADE_IDS = {
    ["2018"] = true, ["3100"] = true, ["3538"] = true, ["9785"] = true,   -- Blacksmithing
    ["2108"] = true, ["3104"] = true, ["3811"] = true, ["10662"] = true,  -- Leatherworking
    ["3908"] = true, ["3909"] = true, ["3910"] = true, ["12180"] = true,  -- Tailoring
    ["2259"] = true, ["3101"] = true, ["3464"] = true, ["11611"] = true,  -- Alchemy
    ["4036"] = true, ["4037"] = true, ["4038"] = true, ["12656"] = true,  -- Engineering
}

-- Extract hyperlinks and return:
--   plainText: human-readable text with [Link Name] kept
--   linkInfo:  { count, hasItem, hasEnchant, hasSpell, hasQuest, tradeCat, ids = {}, names = {} }
function Normalize.ExtractHyperlinks(raw)
    local linkInfo = {
        count = 0,
        hasItem = false,
        hasEnchant = false,
        hasSpell = false,
        hasQuest = false,
        tradeCat = nil,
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
                if lid then
                    if ENCHANTING_TRADE_IDS[lid] then
                        linkInfo.tradeCat = "enchanting"
                    elseif CRAFTING_TRADE_IDS[lid] then
                        linkInfo.tradeCat = "crafting"
                    end
                end
            elseif ltype == "quest" then
                linkInfo.hasQuest = true
            end
            if lid then
                table_insert(linkInfo.ids, ltype .. ":" .. lid)
            end
        end
        local cleanDisp = string_gsub(display or "", "[%[%]]", "")
        if cleanDisp ~= "" then
            table_insert(linkInfo.names, Normalize.Utf8Fold(cleanDisp))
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
    -- Support ASCII and UTF-8 guild names while ignoring MS>OS, <3, and <SUMMON TANARIS 2G>
    for candidate in string_gmatch(text, "<([A-Za-z\128-\255][A-Za-z0-9\128-\255 '%-]-)>") do
        local trimmed = string_match(candidate, "^%s*(.-)%s*$")
        local charLen = trimmed and Normalize.Utf8Measure(trimmed) or 0
        if trimmed and charLen >= 2 and charLen <= 30 then
            local lower = Normalize.Utf8Fold(trimmed)
            -- Guard against common non-guild angle phrases and summon/trade bots like <SUMMON TANARIS 2G>
            local rejected = (lower == "ms" or lower == "os" or lower == "hr" or lower == "sr")
                or (string_find(lower, "%d+%s*[gk]%f[%W]") ~= nil)
                or (string_find(lower, "%d+%s*gold") ~= nil)
            if not rejected then
                for w in string_gmatch(lower, "[%w\128-\255]+") do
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
    if string_find(lower, "%f[%d]%d+%s*po%f[%W]") then return true end     -- French "pièces d'or"
    if string_find(lower, "%f[%d]%d+%s*oro%f[%W]") then return true end    -- Spanish/Italian
    if string_find(lower, "%f[%d]%d+%s*г") then return true end            -- Russian "5г"
    if string_find(lower, "%f[%d]%d+%s*골") then return true end           -- Korean "5골"
    if string_find(lower, "%f[%d]%d+%s*金") then return true end           -- Chinese "5金"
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
    local s = Normalize.Utf8Fold(plainText or "")
    -- Collapse repeated exclamation/punctuation/spam fillers while preserving UTF-8 multibyte letters
    s = string_gsub(s, "([a-z])%1%1+", "%1%1") -- "wts!!!!" / "summmmm" -> "summ"
    s = string_gsub(s, "[^%w%s\128-\255]", " ")
    s = string_gsub(s, "%s+", " ")
    s = string_match(s, "^%s*(.-)%s*$") or ""
    local _, nonLinkLen = Normalize.Utf8Measure(s)
    -- Append sorted hyperlink IDs so linking different items produces distinct hashes
    if linkInfo and #linkInfo.ids > 0 then
        local idsCopy = {}
        for i = 1, #linkInfo.ids do idsCopy[i] = linkInfo.ids[i] end
        table_sort(idsCopy)
        s = s .. " |" .. table_concat(idsCopy, ",")
    end
    return s, nonLinkLen
end

-- Extract UTF-8-aware word unigrams, bigrams, Cyrillic prefix stems, CJK char bigrams & ASCII char 3-grams
function Normalize.Tokenize(cleanText)
    local tokens = {}
    local tokenSet = {}
    local bigrams = {}
    local charGrams = {}
    local charSet = {}

    local function addTok(tok)
        if tok and tok ~= "" then
            table_insert(tokens, tok)
            tokenSet[tok] = true
        end
    end

    -- Ignore appended link id suffix for text tokenization
    local body = string_match(cleanText, "^([^|]+)") or cleanText
    local rawWords = {}
    for w in string_gmatch(body, "[%w\128-\255]+") do
        if #w >= 1 then
            table_insert(rawWords, w)
            addTok(w)
            -- Handle CJK / Hangul runs (no spaces in Chinese; agglutinative suffixes in Korean)
            local b1 = string_byte(w, 1)
            if b1 and b1 >= 0xE4 and b1 <= 0xED then
                local glyphs = {}
                local pos = 1
                local wlen = #w
                while pos <= wlen do
                    local gb = string_byte(w, pos)
                    local step = Utf8CharBytes(gb)
                    local stop = pos + step - 1
                    if stop > wlen then stop = wlen end
                    if step == 3 and gb >= 0xE4 and gb <= 0xED then
                        table_insert(glyphs, string_sub(w, pos, stop))
                    end
                    pos = stop + 1
                end
                if #glyphs >= 2 then
                    local maxG = (#glyphs < 24) and #glyphs or 24
                    for g = 1, maxG do
                        if not tokenSet[glyphs[g]] then
                            addTok(glyphs[g])
                        end
                        if g < maxG then
                            local cbg = glyphs[g] .. glyphs[g + 1]
                            if not tokenSet[cbg] then
                                addTok(cbg)
                            end
                        end
                    end
                end
            end
        end
    end

    -- Word bigrams (adjacent space-delimited words)
    for i = 1, #rawWords - 1 do
        local bg = rawWords[i] .. "_" .. rawWords[i + 1]
        table_insert(bigrams, bg)
    end

    -- Bounded char 3-grams on ASCII words + 4-char UTF-8 prefix stems on Cyrillic words
    local gramCount = 0
    for i = 1, #rawWords do
        local w = rawWords[i]
        if not string_find(w, "[\128-\255]") then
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
        else
            local b1 = string_byte(w, 1)
            if (b1 == 0xD0 or b1 == 0xD1) and #w >= 8 then
                -- First 4 Cyrillic characters (8 UTF-8 bytes) catch Russian case inflections
                local p4 = "~" .. string_sub(w, 1, 8)
                if not charSet[p4] then
                    charSet[p4] = true
                    gramCount = gramCount + 1
                    charGrams[gramCount] = p4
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
    local lower = Normalize.Utf8Fold(plainText)
    local cleanText, nonLinkLen = Normalize.CleanForDedupe(plainText, linkInfo)
    local tokens, tokenSet, bigrams, charGrams = Normalize.Tokenize(cleanText)

    local guildTag = Normalize.ExtractGuildTag(plainText)
    local hasGold = Normalize.HasGoldFee(lower)
    local isUrgent, urgentLabel = Normalize.ExtractUrgentSlot(lower)
    local lootRules = Normalize.ExtractLootRules(lower)
    local hasSchedule = Normalize.HasSchedule(lower)
    local senderClass = overrideClass or QB.SafeAPI.GetClassFromGUID(guid)

    local chanLower = Normalize.Utf8Fold(channelBase or "")
    local isLFM = (string_find(lower, "%f[%w]lf%d*m%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]lfg%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]need%s+%d*%s*tanks?%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]need%s+%d*%s*heals?%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]need%s+%d*%s*dps%f[%W]") ~= nil)
        or (string_find(lower, "лфм", 1, true) ~= nil)
        or (string_find(lower, "лфг", 1, true) ~= nil)
        or (string_find(lower, "нид ", 1, true) ~= nil)
        or (string_find(lower, "开组", 1, true) ~= nil)
        or (string_find(lower, "開組", 1, true) ~= nil)
        or (string_find(lower, "파티구", 1, true) ~= nil)
        or (string_find(lower, "공대모집", 1, true) ~= nil)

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
    local trimmedLower = string_match(lower or "", "^%s*(.-)%s*$") or ""
    if string_sub(trimmedLower, -1) == "?" or string_sub(trimmedLower, 1, 1) == "?" then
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
        or string_find(lower, "%f[%w]recruiting%f[%W]")
        -- Multilingual Trade / LFG / Recruiting verbs (DE/FR/ES/PT/IT/RU/ZH/KO)
        or string_find(lower, "%f[%w]suche%f[%W]") or string_find(lower, "%f[%w]suchen%f[%W]")
        or string_find(lower, "%f[%w]verkaufe%f[%W]") or string_find(lower, "%f[%w]kaufe%f[%W]")
        or string_find(lower, "%f[%w]bietet?%f[%W]") or string_find(lower, "%f[%w]rekrutiert%f[%W]")
        or string_find(lower, "%f[%w]vends?%f[%W]") or string_find(lower, "%f[%w]achete%f[%W]")
        or string_find(lower, "%f[%w]cherche%f[%W]") or string_find(lower, "%f[%w]recrute%f[%W]")
        or string_find(lower, "%f[%w]recrutons%f[%W]")
        or string_find(lower, "%f[%w]vendo%f[%W]") or string_find(lower, "%f[%w]compro%f[%W]")
        or string_find(lower, "%f[%w]busco%f[%W]") or string_find(lower, "%f[%w]buscamos%f[%W]")
        or string_find(lower, "%f[%w]recluta%f[%W]") or string_find(lower, "%f[%w]reclutando%f[%W]")
        or string_find(lower, "%f[%w]recruta%f[%W]") or string_find(lower, "%f[%w]recrutando%f[%W]")
        or string_find(lower, "%f[%w]procuro%f[%W]") or string_find(lower, "%f[%w]procurando%f[%W]")
        or string_find(lower, "%f[%w]cerco%f[%W]")
        or string_find(lower, "продам", 1, true) or string_find(lower, "продаю", 1, true)
        or string_find(lower, "куплю", 1, true) or string_find(lower, "ищу", 1, true)
        or string_find(lower, "набор", 1, true) or string_find(lower, "набирает", 1, true)
        or string_find(lower, "требуются", 1, true) or string_find(lower, "нужен ", 1, true)
        or string_find(lower, "нужны ", 1, true)
        or string_find(lower, "招人", 1, true) or string_find(lower, "招募", 1, true)
        or string_find(lower, "收人", 1, true) or string_find(lower, "出售", 1, true)
        or string_find(lower, "收购", 1, true) or string_find(lower, "收購", 1, true)
        or string_find(lower, "求购", 1, true) or string_find(lower, "求購", 1, true)
        or string_find(lower, "代工", 1, true) or string_find(lower, "免费附魔", 1, true)
        or string_find(lower, "拉人", 1, true) or string_find(lower, "开门", 1, true)
        or string_find(lower, "開門", 1, true) or string_find(lower, "开锁", 1, true)
        or string_find(lower, "開鎖", 1, true)
        or string_find(lower, "팝니다", 1, true) or string_find(lower, "삽니다", 1, true)
        or string_find(lower, "구합니다", 1, true) or string_find(lower, "모집", 1, true)
        or string_find(lower, "구해요", 1, true) then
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
        or string_find(lower, "%f[%w]wisp%f[%W]")
        or string_find(lower, "%f[%w]inv%f[%W]")
        or string_find(lower, "%f[%w]pm%s+me%f[%W]")
        or string_find(lower, "%f[%w]msg%s+me%f[%W]")
        or string_find(lower, "%f[%w]msg%s+for%f[%W]")
        or string_find(lower, "%f[%w]message%s+me%f[%W]")
        or string_find(lower, "%f[%w]message%s+for%f[%W]")
        or string_find(lower, "%f[%w]for%s+more%s+info")
        or string_find(lower, "%f[%w]for%s+info%f[%W]")
        or string_find(lower, "%f[%w]mp%f[%W]")
        or string_find(lower, "%f[%w]chucho%f[%W]")
        or string_find(lower, "%f[%w]susurr")
        or string_find(lower, "%f[%w]sussurr")
        or string_find(lower, "%f[%w]fluster")
        or string_find(lower, "пм", 1, true) or string_find(lower, "в лс", 1, true)
        or string_find(lower, "инв", 1, true) or string_find(lower, "шепот", 1, true)
        or string_find(lower, "密", 1, true) or string_find(lower, "私聊", 1, true)
        or string_find(lower, "귓", 1, true) then
        structFeats["__has_whisper_cta"] = true
    end
    if hasGold
        or string_find(lower, "%f[%w]tips?%f[%W]")
        or string_find(lower, "%f[%w]free%f[%W]")
        or string_find(lower, "%f[%w]cod%f[%W]")
        or string_find(lower, "%f[%w]gratis%f[%W]")
        or string_find(lower, "%f[%w]gratuit%f[%W]")
        or string_find(lower, "%f[%w]trinkgeld%f[%W]")
        or string_find(lower, "%f[%w]propina%f[%W]")
        or string_find(lower, "бесплатно", 1, true) or string_find(lower, "чаевые", 1, true)
        or string_find(lower, "免费", 1, true) or string_find(lower, "免費", 1, true)
        or string_find(lower, "무료", 1, true) then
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
    if linkInfo.tradeCat == "enchanting" then structFeats["__link_trade_enchanting"] = true end
    if linkInfo.tradeCat == "crafting" then structFeats["__link_trade_crafting"] = true end
    if linkInfo.hasItem then structFeats["__link_item"] = true end
    if linkInfo.hasQuest then structFeats["__link_quest"] = true end
    if chanLower:find("trade", 1, true) or chanLower:find("handel", 1, true)
        or chanLower:find("commerce", 1, true) or chanLower:find("comercio", 1, true)
        or chanLower:find("commercio", 1, true) or chanLower:find("торговл", 1, true)
        or chanLower:find("거래", 1, true) or chanLower:find("交易", 1, true) then
        structFeats["__chan_trade"] = true
    end
    if chanLower:find("service", 1, true) or chanLower:find("dienst", 1, true)
        or chanLower:find("servicio", 1, true) or chanLower:find("услуг", 1, true) then
        structFeats["__chan_services"] = true
    end
    if chanLower:find("lookingforgroup", 1, true) or chanLower == "lfg"
        or chanLower:find("suche nach gruppe", 1, true) or chanLower:find("recherche de groupe", 1, true)
        or chanLower:find("buscar grupo", 1, true) or chanLower:find("procurando grupo", 1, true)
        or chanLower:find("поиск спутников", 1, true) or chanLower:find("파티찾기", 1, true)
        or chanLower:find("寻求组队", 1, true) or chanLower:find("尋求組隊", 1, true) then
        structFeats["__chan_lfg"] = true
    end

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
