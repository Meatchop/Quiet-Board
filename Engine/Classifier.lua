local _, QB = ...

local Classifier = {}
QB.Classifier = Classifier

local math_exp   = math.exp
local math_sqrt  = math.sqrt
local math_max   = math.max
local math_min   = math.min
local string_find  = string.find
local string_lower = string.lower
local table_insert = table.insert
local table_sort   = table.sort

local function Sigmoid(x)
    if x >= 15 then return 0.9999997 end
    if x <= -15 then return 0.0000003 end
    return 1.0 / (1.0 + math_exp(-x))
end

---------------------------------------------------------------------------
-- 24-dim Semantic Embedding Helpers
---------------------------------------------------------------------------

local function ComputeUnitVector(tokens, extraKeys)
    local Model = QB.SemanticModel
    local dim = Model.dim
    local vectors = Model.vectors
    local vec = {}
    for d = 1, dim do vec[d] = 0 end

    local hits = 0
    for i = 1, #tokens do
        local tv = vectors[tokens[i]]
        if tv then
            hits = hits + 1
            for d = 1, dim do
                vec[d] = vec[d] + tv[d]
            end
        end
    end

    if extraKeys then
        for i = 1, #extraKeys do
            local tv = vectors[extraKeys[i]]
            if tv then
                hits = hits + 1
                for d = 1, dim do
                    vec[d] = vec[d] + tv[d]
                end
            end
        end
    end

    if hits == 0 then
        return vec, 0
    end

    local normSq = 0
    for d = 1, dim do
        normSq = normSq + vec[d] * vec[d]
    end
    if normSq <= 0 then
        return vec, 0
    end
    local inv = 1.0 / math_sqrt(normSq)
    for d = 1, dim do
        vec[d] = vec[d] * inv
    end
    return vec, hits
end

function Classifier.CosineSimilarity(vecA, vecB)
    if not vecA or not vecB then return 0 end
    local dim = QB.SemanticModel.dim
    local dot, nA, nB = 0, 0, 0
    for d = 1, dim do
        local a = vecA[d] or 0
        local b = vecB[d] or 0
        dot = dot + a * b
        nA = nA + a * a
        nB = nB + b * b
    end
    if nA <= 0 or nB <= 0 then return 0 end
    return dot / math_sqrt(nA * nB)
end

-- Fast dot when vecA is already unit-normalized and proto is raw quantized
local function UnitProtoCosine(unitVec, proto)
    if not unitVec or not proto then return 0 end
    local dim = QB.SemanticModel.dim
    local dot, nP = 0, 0
    for d = 1, dim do
        local p = proto[d] or 0
        dot = dot + (unitVec[d] or 0) * p
        nP = nP + p * p
    end
    if nP <= 0 then return 0 end
    return dot / math_sqrt(nP)
end

---------------------------------------------------------------------------
-- Instance Anchor Detection (Forever Raids + Forever & Classic Dungeons)
---------------------------------------------------------------------------

local function MatchPhrase(lower, phrase)
    if string_find(phrase, "[\128-\255]") then
        return string_find(lower, phrase, 1, true) ~= nil
    end
    return string_find(lower, "%f[%w]" .. phrase .. "%f[%W]") ~= nil
end

local function HasRaidGroupContext(analysis)
    if analysis.isLFM or #analysis.lootRules > 0 then return true end
    local l = analysis.lower
    if string_find(l, "%f[%w]raid%f[%W]") or string_find(l, "%f[%w]tank%f[%W]")
        or string_find(l, "%f[%w]heal") or string_find(l, "%f[%w]dps%f[%W]")
        or string_find(l, "%f[%w]pug%f[%W]") or string_find(l, "%f[%w]fresh%f[%W]")
        or string_find(l, "%f[%w]spot%f[%W]") or string_find(l, "%f[%w]attuned%f[%W]")
        or string_find(l, "%f[%w]heiler%f[%W]") or string_find(l, "%f[%w]soigneur%f[%W]")
        or string_find(l, "%f[%w]sanador%f[%W]") or string_find(l, "%f[%w]curandeiro%f[%W]")
        or string_find(l, "рейд", 1, true) or string_find(l, "танк", 1, true) or string_find(l, "хил", 1, true)
        or string_find(l, "공대", 1, true) or string_find(l, "탱커", 1, true) or string_find(l, "힐러", 1, true)
        or string_find(l, "团本", 1, true) or string_find(l, "坦克", 1, true) or string_find(l, "治疗", 1, true) then
        return true
    end
    return false
end

local function IsSummonOrPortalAd(analysis)
    if analysis.isLFM or #analysis.lootRules > 0 then return false end
    local l = analysis.lower
    -- Real raid/dungeon LFM messages that happen to mention "summons ready" are NOT summon ads
    if string_find(l, "summons?%s+ready") or string_find(l, "have%s+summons?")
        or string_find(l, "%f[%w]pugs?%f[%W]") or string_find(l, "%f[%w]raid%f[%W]") then
        return false
    end
    if string_find(l, "%f[%w]summ") or string_find(l, "%f[%w]taxi%f[%W]")
        or string_find(l, "%f[%w]wuber%f[%W]") or string_find(l, "%f[%w]clickers?%f[%W]")
        or string_find(l, "%f[%w]portals?%f[%W]") or string_find(l, "%f[%w]ports?%f[%W]")
        or string_find(l, "beschwor") or string_find(l, "invoc") or string_find(l, "portail")
        or string_find(l, "сумм", 1, true) or string_find(l, "призыв", 1, true) or string_find(l, "портал", 1, true)
        or string_find(l, "소환", 1, true) or string_find(l, "포탈", 1, true)
        or string_find(l, "拉人", 1, true) or string_find(l, "开门", 1, true) or string_find(l, "開門", 1, true) then
        return true
    end
    return false
end

local function DetectRaids(analysis)
    if IsSummonOrPortalAd(analysis) then return {} end
    local lower = analysis.lower
    local hasCtx = HasRaidGroupContext(analysis)
    local found = {}
    for _, raid in ipairs(QB.Data.RAIDS) do
        local hit = false
        for _, alias in ipairs(raid.aliases) do
            if MatchPhrase(lower, alias) then
                -- Guard against "Onyxia head dropping" world buff calls
                if raid.id == "onyxia" and (string_find(lower, "%f[%w]head%f[%W]") or string_find(lower, "%f[%w]drop")) and not analysis.isLFM then
                    hit = false
                else
                    hit = true
                end
                break
            end
        end
        if not hit and hasCtx and raid.contextAliases then
            for _, alias in ipairs(raid.contextAliases) do
                if MatchPhrase(lower, alias) then
                    hit = true
                    break
                end
            end
        end
        if hit then
            table_insert(found, raid.id)
        end
    end
    return found
end

local function DetectDungeons(analysis)
    if IsSummonOrPortalAd(analysis) then return {} end
    local lower = analysis.lower
    local hasCtx = HasRaidGroupContext(analysis) or analysis.hasGold
        or (string_find(lower, "%f[%w]run%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]runs%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]boost%f[%W]") ~= nil)
        or (string_find(lower, "%f[%w]quest%f[%W]") ~= nil)
    local found = {}
    for _, dng in ipairs(QB.Data.DUNGEONS) do
        local hit = false
        for _, alias in ipairs(dng.aliases) do
            if MatchPhrase(lower, alias) then
                hit = true
                break
            end
        end
        if not hit and hasCtx and dng.contextAliases then
            for _, alias in ipairs(dng.contextAliases) do
                if MatchPhrase(lower, alias) then
                    -- Guard "dm" when clearly talking about summon to Dire Maul vs Deadmines
                    if alias == "dm" and (string_find(lower, "summ") or string_find(lower, "tribute")) then
                        hit = false
                    else
                        hit = true
                    end
                    break
                end
            end
        end
        if hit then
            table_insert(found, dng.id)
        end
    end
    return found
end

local function HasPvPContext(analysis)
    if analysis.isLFM then return true end
    local l = analysis.lower
    if string_find(l, "%f[%w]pvp%f[%W]") or string_find(l, "%f[%w]wpvp%f[%W]")
        or string_find(l, "%f[%w]bgs?%f[%W]") or string_find(l, "%f[%w]battlegrounds?%f[%W]")
        or string_find(l, "%f[%w]premades?%f[%W]") or string_find(l, "%f[%w]honor%f[%W]")
        or string_find(l, "%f[%w]queu") or string_find(l, "%f[%w]que%f[%W]")
        or string_find(l, "%f[%w]marks?%f[%W]") or string_find(l, "%f[%w]fc%f[%W]")
        or string_find(l, "%f[%w]flag%f[%W]") or string_find(l, "%f[%w]hk%f[%W]")
        or string_find(l, "%f[%w]hks%f[%W]") or string_find(l, "%f[%w]rank")
        or string_find(l, "%f[%w]r1[0-4]%f[%W]") or string_find(l, "%f[%w]lf%s+")
        or string_find(l, "%f[%w]heals?%f[%W]") or string_find(l, "%f[%w]healers?%f[%W]")
        or string_find(l, "%f[%w]pst%f[%W]") or string_find(l, "/w%f[%W]")
        or string_find(l, "%f[%w]schlachtfeld") or string_find(l, "%f[%w]champ%s+de%s+bataille")
        or string_find(l, "%f[%w]campo%s+de%s+batalla") or string_find(l, "%f[%w]campo%s+de%s+batalha")
        or string_find(l, "пвп", 1, true) or string_find(l, "бг", 1, true) or string_find(l, "примейд", 1, true)
        or string_find(l, "전장", 1, true) or string_find(l, "战场", 1, true) or string_find(l, "戰場", 1, true) then
        return true
    end
    return false
end

local function DetectBattlegrounds(analysis)
    local lower = analysis.lower
    local hasCtx = HasPvPContext(analysis)
    local isBRD = string_find(lower, "%f[%w]brd%f[%W]") ~= nil
        or string_find(lower, "blackrock%s+depths") ~= nil
        or string_find(lower, "%f[%w]anger%f[%W]") ~= nil
        or string_find(lower, "%f[%w]angerforge%f[%W]") ~= nil
        or string_find(lower, "%f[%w]gorosh%f[%W]") ~= nil
        or string_find(lower, "%f[%w]savage%s+gladiator") ~= nil
    local found = {}
    for _, bg in ipairs(QB.Data.BATTLEGROUNDS or {}) do
        local hit = false
        for _, alias in ipairs(bg.aliases) do
            if MatchPhrase(lower, alias) then
                hit = true
                break
            end
        end
        if not hit and hasCtx and bg.contextAliases then
            for _, alias in ipairs(bg.contextAliases) do
                if MatchPhrase(lower, alias) then
                    -- Guard BRD "arena anger" dungeon runs from triggering World PvP Arena
                    if alias == "arena" and isBRD then
                        hit = false
                    else
                        hit = true
                    end
                    break
                end
            end
        end
        if hit then
            table_insert(found, bg.id)
        end
    end
    return found
end

---------------------------------------------------------------------------
-- Sub-tag Extractors (Roles, Service Roles, Summon/Portal, Guild Vibe, Buffs)
---------------------------------------------------------------------------

local function ExtractRoles(lower)
    local roles = {}
    if string_find(lower, "%f[%w]tanks?%f[%W]") or string_find(lower, "%f[%w]tanking%f[%W]")
        or string_find(lower, "%f[%w]prot%f[%W]") or string_find(lower, "%f[%w]mt%f[%W]") or string_find(lower, "%f[%w]ot%f[%W]")
        or string_find(lower, "%f[%w]fc%f[%W]") or string_find(lower, "flag%s+carrier")
        or string_find(lower, "танк", 1, true) or string_find(lower, "탱커", 1, true) or string_find(lower, "坦克", 1, true) then
        roles.tank = true
    end
    if string_find(lower, "%f[%w]heals?%f[%W]") or string_find(lower, "%f[%w]healers?%f[%W]")
        or string_find(lower, "%f[%w]healing%f[%W]") or string_find(lower, "%f[%w]resto%f[%W]")
        or string_find(lower, "%f[%w]holy%f[%W]") or string_find(lower, "%f[%w]disc%f[%W]")
        or string_find(lower, "%f[%w]heiler%f[%W]") or string_find(lower, "%f[%w]soigneur%f[%W]")
        or string_find(lower, "%f[%w]sanador%f[%W]") or string_find(lower, "%f[%w]curandeiro%f[%W]")
        or string_find(lower, "хил", 1, true) or string_find(lower, "힐러", 1, true)
        or string_find(lower, "治疗", 1, true) or string_find(lower, "治療", 1, true) then
        roles.heal = true
    end
    if string_find(lower, "%f[%w]dps%f[%W]") or string_find(lower, "%f[%w]ranged%f[%W]") or string_find(lower, "%f[%w]melee%f[%W]")
        or string_find(lower, "дд", 1, true) or string_find(lower, "딜러", 1, true) or string_find(lower, "输出", 1, true) then
        roles.dps = true
    end
    return roles
end

local function ExtractGuildVibe(lower)
    local vibes = {}
    if string_find(lower, "%f[%w]casual%f[%W]") or string_find(lower, "%f[%w]social%f[%W]")
        or string_find(lower, "%f[%w]leveling%f[%W]") or string_find(lower, "%f[%w]friendly%f[%W]")
        or string_find(lower, "%f[%w]chill%f[%W]") or string_find(lower, "%f[%w]familie")
        or string_find(lower, "казуал", 1, true) or string_find(lower, "休闲", 1, true) or string_find(lower, "친목", 1, true) then
        vibes.casual = true
    end
    if string_find(lower, "semi[%s%-]?hc") or string_find(lower, "semi[%s%-]?hardcore") then
        vibes.semihc = true
    elseif string_find(lower, "%f[%w]hardcore%f[%W]") or string_find(lower, "%f[%w]hc%f[%W]") or string_find(lower, "%f[%w]speedrun")
        or string_find(lower, "хардкор", 1, true) or string_find(lower, "硬核", 1, true) then
        vibes.hardcore = true
    end
    if string_find(lower, "%f[%w]pvp%f[%W]") or string_find(lower, "%f[%w]premade") or string_find(lower, "%f[%w]bg%f[%W]")
        or string_find(lower, "пвп", 1, true) or string_find(lower, "전장", 1, true) or string_find(lower, "战场", 1, true) then
        vibes.pvp = true
    end
    return vibes
end

local function ExtractSummonSub(lower, senderClass, primaryCat, isLFM)
    local isSummon = string_find(lower, "summ") ~= nil or string_find(lower, "%f[%w]taxi%f[%W]") ~= nil
        or string_find(lower, "%f[%w]clickers?%f[%W]") ~= nil or string_find(lower, "%f[%w]wuber%f[%W]") ~= nil
        or string_find(lower, "beschwor") ~= nil or string_find(lower, "invoc") ~= nil
        or string_find(lower, "сумм", 1, true) ~= nil or string_find(lower, "призыв", 1, true) ~= nil
        or string_find(lower, "소환", 1, true) ~= nil or string_find(lower, "拉人", 1, true) ~= nil
        or string_find(lower, "飞机", 1, true) ~= nil or string_find(lower, "飛機", 1, true) ~= nil

    local isPortal = string_find(lower, "%f[%w]ports?%f[%W]") ~= nil or string_find(lower, "%f[%w]portals?%f[%W]") ~= nil
        or string_find(lower, "%f[%w]portail") ~= nil or string_find(lower, "%f[%w]portale") ~= nil
        or string_find(lower, "%f[%w]teleport%f[%W]") ~= nil
        or string_find(lower, "портал", 1, true) ~= nil or string_find(lower, "порт ", 1, true) ~= nil
        or string_find(lower, "포탈", 1, true) ~= nil or string_find(lower, "开门", 1, true) ~= nil
        or string_find(lower, "開門", 1, true) ~= nil or string_find(lower, "传送门", 1, true) ~= nil

    -- Guard out elemental/alchemy reagent items ("Essence of Water", "Elemental Water", etc.)
    local isWaterReagent = string_find(lower, "essence%s+of%s+water") ~= nil
        or string_find(lower, "elemental%s+water") ~= nil
        or string_find(lower, "globe%s+of%s+water") ~= nil

    local hasWaterWord = (not isWaterReagent) and (
        string_find(lower, "%f[%w]water%f[%W]") ~= nil
        or string_find(lower, "%f[%w]drinks?%f[%W]") ~= nil
        or string_find(lower, "вода", 1, true) ~= nil
        or string_find(lower, "물", 1, true) ~= nil
        or string_find(lower, "大水", 1, true) ~= nil
    )
    local hasFoodWord = string_find(lower, "%f[%w]food%f[%W]") ~= nil
        or string_find(lower, "%f[%w]bread%f[%W]") ~= nil
        or string_find(lower, "%f[%w]biscuits?%f[%W]") ~= nil
        or string_find(lower, "%f[%w]muffins?%f[%W]") ~= nil
        or string_find(lower, "еда", 1, true) ~= nil
        or string_find(lower, "빵", 1, true) ~= nil
        or string_find(lower, "面包", 1, true) ~= nil
        or string_find(lower, "麵包", 1, true) ~= nil
    local hasMageWord = string_find(lower, "%f[%w]mages?%f[%W]") ~= nil
    local hasMageCue = (senderClass == "MAGE")
        or isPortal
        or hasMageWord
        or string_find(lower, "conjure") ~= nil
        or string_find(lower, "crystal%s+water") ~= nil
        or string_find(lower, "sparkling%s+water") ~= nil
        or string_find(lower, "mineral%s+water") ~= nil
        or string_find(lower, "sweet%s+roll") ~= nil
        or string_find(lower, "cinnamon%s+roll") ~= nil
        or string_find(lower, "refreshment") ~= nil
        or string_find(lower, "wubereats") ~= nil
        or string_find(lower, "lvl%s*%d+%s*water") ~= nil
        or string_find(lower, "level%s*%d+%s*water") ~= nil
        or string_find(lower, "free%s+water") ~= nil
        or string_find(lower, "free%s+food") ~= nil

    local isFoodWater = (hasWaterWord and hasFoodWord)
        or ((hasWaterWord or hasFoodWord) and hasMageCue)
        or (string_find(lower, "conjure") ~= nil and not isWaterReagent)

    -- Other Mage services: Mage boosts / 1-pull AoE carries / Arcane Intellect / general Mage services
    -- Explicitly exclude profession ads, guild ads, and normal group LFM
    local isNonMageDomain = (primaryCat == "enchanting" or primaryCat == "crafting"
        or primaryCat == "lockboxes" or primaryCat == "guilds")
    local hasBoostWord = string_find(lower, "%f[%w]boost") ~= nil
        or string_find(lower, "%f[%w]carr[yi]") ~= nil
        or string_find(lower, "1[%-%s]?pull") ~= nil
        or string_find(lower, "one[%-%s]?pull") ~= nil
        or string_find(lower, "aoe%s+farm") ~= nil
        or string_find(lower, "power%s*level") ~= nil
    local isMageBoost = (not isNonMageDomain) and (not isLFM) and hasBoostWord and (
        senderClass == "MAGE"
        or hasMageWord
        or string_find(lower, "1[%-%s]?pull") ~= nil
        or string_find(lower, "one[%-%s]?pull") ~= nil
        or string_find(lower, "aoe%s+boost") ~= nil
        or string_find(lower, "aoe%s+carry") ~= nil
    )
    local isMageOther = isMageBoost
        or ((not isNonMageDomain) and (not isLFM) and (
            string_find(lower, "mage%s+service") ~= nil
            or string_find(lower, "mage%s+lfw") ~= nil
            or string_find(lower, "arcane%s+intellect") ~= nil
            or string_find(lower, "arcane%s+brilliance") ~= nil
            or string_find(lower, "wubereats") ~= nil
        ))

    local isMageService = (not isNonMageDomain) and (isPortal or isFoodWater or isMageOther)
    if primaryCat == "summons" and not isSummon and not isMageService then
        if senderClass == "WARLOCK" then isSummon = true
        elseif senderClass == "MAGE" then isMageService = true end
    end
    return isSummon, isPortal, isFoodWater, isMageOther, isMageBoost, isMageService
end

local function ExtractBuffSub(lower)
    local isLayer = string_find(lower, "%f[%w]layers?%f[%W]") ~= nil
        or string_find(lower, "%f[%w]ebene%f[%W]") ~= nil
        or string_find(lower, "%f[%w]couche%f[%W]") ~= nil
        or string_find(lower, "%f[%w]capa%f[%W]") ~= nil
        or string_find(lower, "слой", 1, true) ~= nil
        or string_find(lower, "слоя", 1, true) ~= nil
        or string_find(lower, "위상", 1, true) ~= nil
        or string_find(lower, "位面", 1, true) ~= nil
    local isWBuff = string_find(lower, "%f[%w]wbuffs?%f[%W]") ~= nil
        or string_find(lower, "world%s+buff") ~= nil
        or string_find(lower, "%f[%w]head%f[%W]") ~= nil
        or string_find(lower, "%f[%w]kopf%f[%W]") ~= nil
        or string_find(lower, "%f[%w]tete%f[%W]") ~= nil
        or string_find(lower, "%f[%w]cabeza%f[%W]") ~= nil
        or string_find(lower, "голов", 1, true) ~= nil
        or string_find(lower, "баф", 1, true) ~= nil
        or string_find(lower, "龙头", 1, true) ~= nil
        or string_find(lower, "龍頭", 1, true) ~= nil
        or string_find(lower, "세계버프", 1, true) ~= nil
        or string_find(lower, "%f[%w]rend%f[%W]") ~= nil
        or string_find(lower, "%f[%w]wcb%f[%W]") ~= nil
        or string_find(lower, "%f[%w]songflower%f[%W]") ~= nil
        or string_find(lower, "%f[%w]dmf%f[%W]") ~= nil
        or string_find(lower, "%f[%w]darkmoon%f[%W]") ~= nil
        or string_find(lower, "%f[%w]dropping%f[%W]") ~= nil
    return isWBuff, isLayer
end

---------------------------------------------------------------------------
-- Core Hybrid Semantic Classification
---------------------------------------------------------------------------

local function CollectFeatureSet(analysis, raidsFound, dungeonsFound, bgsFound)
    local feats = {}
    local list = {}
    local function add(f)
        if f and not feats[f] then
            feats[f] = true
            table_insert(list, f)
        end
    end

    for i = 1, #analysis.tokens do add(analysis.tokens[i]) end
    for i = 1, #analysis.bigrams do add(analysis.bigrams[i]) end
    for i = 1, #analysis.charGrams do add(analysis.charGrams[i]) end
    for k in pairs(analysis.structFeats) do add(k) end
    if #raidsFound > 0 then add("__raid_anchor") end
    if #dungeonsFound > 0 then add("__dungeon_anchor") end
    if bgsFound and #bgsFound > 0 then add("__bg_anchor") end

    return feats, list
end

local function ScoreIntent(featList)
    local intentWeights = QB.SemanticModel.intentWeights
    local bestIntent, bestScore = "GENERAL", 0.5
    local scores = {}
    for intent, wmap in pairs(intentWeights) do
        local s = 0
        for i = 1, #featList do
            local w = wmap[featList[i]]
            if w then s = s + w end
        end
        scores[intent] = s
        if s > bestScore then
            bestScore = s
            bestIntent = intent
        end
    end
    return bestIntent, scores
end

local function EscapePattern(s)
    return string.gsub(s, "([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
end

local function FindPhrasePos(text, phrase)
    if not text or not phrase then return nil end
    if string_find(phrase, "[\128-\255]") then
        return string_find(text, phrase, 1, true)
    end
    return string_find(text, "%f[%w]" .. EscapePattern(phrase) .. "%f[%W]")
end

local function FindStrictAliasPos(rawText, lower, alias)
    local esc = EscapePattern(alias)
    local up = EscapePattern(string.upper(alias))
    local pos = rawText and string_find(rawText, "%f[%w]" .. up .. "%f[%W]")
    if pos then return pos end
    -- Also allow lowercase strict alias only in explicit location phrases
    local prepPats = {
        "@%s*" .. esc .. "%f[%W]",
        "%f[%w]in%s+" .. esc .. "%f[%W]",
        "%f[%w]at%s+" .. esc .. "%f[%W]",
        "%f[%w]from%s+" .. esc .. "%f[%W]",
        "%f[%w]to%s+" .. esc .. "%f[%W]",
        "%f[%w]" .. esc .. "%s+2%f[%W]",
        "%f[%w]" .. esc .. "%s+ah%f[%W]",
        "%f[%w]" .. esc .. "%s+bank%f[%W]",
        "%f[%w]" .. esc .. "%s+bridge%f[%W]",
        "/" .. esc .. "%f[%W]",
        "%f[%w]" .. esc .. "/",
    }
    for i = 1, #prepPats do
        local p = string_find(lower, prepPats[i])
        if p then return p end
    end
    return nil
end

local function FindPrepLocation(rawText, lower, locs, builders)
    local bestPos, bestLoc = nil, nil
    for i = 1, #locs do
        local loc = locs[i]
        local function checkAlias(alias, isStrict)
            if string_find(alias, "[\128-\255]") then return end
            local esc = EscapePattern(alias)
            for j = 1, #builders do
                local pat = builders[j](esc)
                local p = string_find(lower, pat)
                if p and (not bestPos or p < bestPos) then
                    if not isStrict or FindStrictAliasPos(rawText, lower, alias) then
                        bestPos = p
                        bestLoc = loc
                    end
                end
            end
        end
        if loc.aliases then
            for a = 1, #loc.aliases do checkAlias(loc.aliases[a], false) end
        end
        if loc.strictAliases then
            for a = 1, #loc.strictAliases do checkAlias(loc.strictAliases[a], true) end
        end
    end
    return bestLoc
end

local ORIGIN_FROM_BUILDERS = {
    function(a) return "%f[%w]from%s+" .. a .. "%f[%W]" end,
}
local ORIGIN_AT_BUILDERS = {
    function(a) return "@%s*" .. a .. "%f[%W]" end,
    function(a) return "%f[%w]in%s+" .. a .. "%f[%W]" end,
    function(a) return "%f[%w]at%s+" .. a .. "%f[%W]" end,
}
local ORIGIN_PORTAL_BUILDERS = {
    function(a) return "%f[%w]" .. a .. "%s+2%s+" end,
    function(a) return "%f[%w]" .. a .. "%s+to%s+" end,
}

local function ExtractLocation(rawText, analysis, primaryCat, channelBase, event, sender, isPortal, isSummon, dungeonsFound)
    local locs = QB.Data.LOCATIONS or {}
    local lower = analysis.lower or ""
    local rawPlain = rawText or ""
    -- Strip WoW hyperlink color/payload noise for clean uppercase checks while keeping link labels
    local rawVisible = string.gsub(rawPlain, "|c%x%x%x%x%x%x%x%x", "")
    rawVisible = string.gsub(rawVisible, "|H[^|]+|h", "")
    rawVisible = string.gsub(rawVisible, "|h|r", "")
    rawVisible = string.gsub(rawVisible, "|r", "")

    -- Guard: avoid matching "Dalaran" dungeon name as a player's city on Dungeon LFM posts
    local hasDalaDungeon = false
    if dungeonsFound then
        for i = 1, #dungeonsFound do
            if dungeonsFound[i] == "dala" then hasDalaDungeon = true; break end
        end
    end

    -- 1. Explicit origin phrasing ("from X", "@ X", "in X", "at X", or portal "X 2 / X to Y")
    local origin = FindPrepLocation(rawVisible, lower, locs, ORIGIN_FROM_BUILDERS)
    if not origin then
        origin = FindPrepLocation(rawVisible, lower, locs, ORIGIN_AT_BUILDERS)
    end
    if not origin and primaryCat == "summons" and isPortal and not isSummon then
        origin = FindPrepLocation(rawVisible, lower, locs, ORIGIN_PORTAL_BUILDERS)
    end
    if origin and not (origin.id == "dalaran" and hasDalaDungeon) then
        return origin.label, { origin.label }
    end

    -- 2. General scan of mentioned cities & zones in message order
    local cityOnly = (primaryCat == "guilds" or primaryCat == "raids" or primaryCat == "dungeons" or primaryCat == "pvp")
    local hits = {}
    local seen = {}
    for i = 1, #locs do
        local loc = locs[i]
        local allowed = (not cityOnly) or (loc.isCity == true)
        if allowed and not (loc.id == "dalaran" and hasDalaDungeon) then
            local bestPos = nil
            if loc.aliases then
                for a = 1, #loc.aliases do
                    local p = FindPhrasePos(lower, loc.aliases[a])
                    if p and (not bestPos or p < bestPos) then bestPos = p end
                end
            end
            if loc.strictAliases then
                for a = 1, #loc.strictAliases do
                    local p = FindStrictAliasPos(rawVisible, lower, loc.strictAliases[a])
                    if p and (not bestPos or p < bestPos) then bestPos = p end
                end
            end
            if bestPos and not seen[loc.id] then
                seen[loc.id] = true
                table_insert(hits, { pos = bestPos, label = loc.label, id = loc.id })
            end
        end
    end

    if #hits > 0 then
        table_sort(hits, function(a, b) return a.pos < b.pos end)
        local labels = {}
        for i = 1, #hits do labels[i] = hits[i].label end
        if #hits >= 2 and primaryCat == "summons" then
            return hits[1].label .. " +" .. tostring(#hits - 1), labels
        end
        return hits[1].label, labels
    end

    -- 3. Zone-bound channel ("General - Stormwind City", "LocalDefense - Tanaris", Yell, Say)
    if QB.SafeAPI and QB.SafeAPI.ExtractChannelZone then
        local chZone = QB.SafeAPI.ExtractChannelZone(channelBase, event)
        if chZone then
            return chZone, { chZone }
        end
    end

    -- 4. Passive roster / friend / recent /who zone cache
    if QB.SafeAPI and QB.SafeAPI.GetSenderZone and sender then
        local sk = QB.SafeAPI.SenderKey(sender)
        local knownZone = sk and QB.SafeAPI.GetSenderZone(sk)
        if knownZone then
            return knownZone, { knownZone }
        end
    end

    return nil, {}
end

function Classifier.Classify(rawText, sender, channelBase, guid, overrideClass, event)
    local analysis = QB.Normalize.Analyze(rawText, sender, channelBase, guid, overrideClass)
    local raidsFound = DetectRaids(analysis)
    local dungeonsFound = DetectDungeons(analysis)
    local bgsFound = DetectBattlegrounds(analysis)
    local featSet, featList = CollectFeatureSet(analysis, raidsFound, dungeonsFound, bgsFound)

    local unitVec, vecHits = ComputeUnitVector(analysis.tokens)
    local Model = QB.SemanticModel
    local userWeights = (QB.db and QB.db.userWeights) or {}

    local scores = {}
    local logits = {}
    local matched = {}
    local matchedList = {}
    local reasonsByCat = {}
    local primaryCat = "other"
    local primaryScore = 0
    local primaryLogit = -1e9

    for _, catId in ipairs(QB.Data.SCORABLE_CATEGORIES) do
        local wmap = Model.weights[catId] or {}
        local umap = userWeights[catId]
        local z = Model.biases[catId] or -2.2
        local contribs = {}

        for i = 1, #featList do
            local f = featList[i]
            local w = wmap[f] or 0
            local uw = (umap and umap[f]) or 0
            local totalW = w + uw
            if totalW ~= 0 then
                z = z + totalW
                table_insert(contribs, { feat = f, weight = totalW })
            end
        end

        local cos = 0
        if vecHits > 0 and Model.prototypes[catId] then
            cos = UnitProtoCosine(unitVec, Model.prototypes[catId])
            local alpha = Model.alpha[catId] or 1.5
            local boost = alpha * cos
            if boost ~= 0 then
                z = z + boost
                if cos >= 0.25 then
                    table_insert(contribs, { feat = string.format("vec_sim(%.2f)", cos), weight = boost })
                end
            end
        end

        local prob = Sigmoid(z)
        scores[catId] = prob
        logits[catId] = z

        -- Sort top 5 contributing signals for explainability ("Why Matched?")
        table_sort(contribs, function(a, b) return math.abs(a.weight) > math.abs(b.weight) end)
        local topReasons = {}
        for i = 1, math_min(5, #contribs) do
            topReasons[i] = contribs[i]
        end
        reasonsByCat[catId] = topReasons

        local thresh = Model.thresholds[catId] or 0.52
        if prob >= thresh then
            matched[catId] = prob
            table_insert(matchedList, catId)
            if z > primaryLogit then
                primaryLogit = z
                primaryScore = prob
                primaryCat = catId
            end
        end
    end

    local intent = ScoreIntent(featList)

    -- Stage 2B: Ad-vs-Conversation binary score (protects normal chat in Silence mode & board)
    local adZ = Model.adBias or -1.6
    local adW = Model.adWeights or {}
    for i = 1, #featList do
        local w = adW[featList[i]]
        if w then adZ = adZ + w end
    end
    local adScore = Sigmoid(adZ)
    local isAd = (adScore >= (Model.adThreshold or 0.62))

    -- Demote obvious casual questions / remarks (low adScore) out of listing categories
    if not isAd and adScore < 0.40 and primaryCat ~= "buffs" then
        matched = { other = 1.0 }
        matchedList = { "other" }
        primaryCat = "other"
        primaryScore = 0.5
        intent = "GENERAL"
    end

    -- Disambiguate Guild Recruitment ads that name-drop raids/dungeons/PvP so they stay in Guilds
    if matched.guilds and scores.guilds >= 0.80 and intent == "RECRUIT" and not analysis.isLFM then
        matched.raids = nil
        matched.dungeons = nil
        matched.pvp = nil
        for i = #matchedList, 1, -1 do
            if matchedList[i] == "raids" or matchedList[i] == "dungeons" or matchedList[i] == "pvp" then
                table.remove(matchedList, i)
            end
        end
        if primaryCat == "raids" or primaryCat == "dungeons" or primaryCat == "pvp" then
            primaryCat = "guilds"
            primaryScore = scores.guilds
            primaryLogit = logits.guilds or 0
        end
    end

    -- Disambiguate Summon / Portal ads that list raid/dungeon destinations (e.g. "WTS SUMMON ... | Hyjal | DireMaul", "LF Hyjal Summ")
    if matched.summons and IsSummonOrPortalAd(analysis) then
        matched.raids = nil
        matched.dungeons = nil
        matched.pvp = nil
        for i = #matchedList, 1, -1 do
            if matchedList[i] == "raids" or matchedList[i] == "dungeons" or matchedList[i] == "pvp" then
                table.remove(matchedList, i)
            end
        end
        if primaryCat == "raids" or primaryCat == "dungeons" or primaryCat == "pvp" then
            primaryCat = "summons"
            primaryScore = scores.summons
            primaryLogit = logits.summons or 0
        end
    end

    -- Disambiguate Trade / Profession ads that mention a raid/dungeon item or hub (e.g. "WTS [Onyxia Hide Backpack]", "Enchanter @ Dalaran")
    if (primaryCat == "trade" or primaryCat == "enchanting" or primaryCat == "lockboxes" or primaryCat == "crafting")
        and not analysis.isLFM and #analysis.lootRules == 0
        and not string_find(analysis.lower, "%f[%w]runs?%f[%W]")
        and not string_find(analysis.lower, "%f[%w]boost")
        and not string_find(analysis.lower, "%f[%w]carry%f[%W]") then
        if matched.raids or matched.dungeons then
            matched.raids = nil
            matched.dungeons = nil
            for i = #matchedList, 1, -1 do
                if matchedList[i] == "raids" or matchedList[i] == "dungeons" then
                    table.remove(matchedList, i)
                end
            end
        end
    end

    -- Keep Raids, Dungeons, and PvP cleanly separated across their own tabs
    if (primaryCat == "pvp" or (matched.pvp and #bgsFound > 0)) and #dungeonsFound == 0 and #raidsFound == 0 then
        if matched.dungeons or matched.raids then
            matched.dungeons = nil
            matched.raids = nil
            for i = #matchedList, 1, -1 do
                if matchedList[i] == "dungeons" or matchedList[i] == "raids" then
                    table.remove(matchedList, i)
                end
            end
        end
    elseif primaryCat == "raids" and #raidsFound > 0 and #dungeonsFound == 0 then
        if matched.dungeons or matched.pvp then
            matched.dungeons = nil
            matched.pvp = nil
            for i = #matchedList, 1, -1 do
                if matchedList[i] == "dungeons" or matchedList[i] == "pvp" then
                    table.remove(matchedList, i)
                end
            end
        end
    elseif primaryCat == "dungeons" and #dungeonsFound > 0 and #raidsFound == 0 and #bgsFound == 0 then
        if matched.raids or matched.pvp then
            matched.raids = nil
            matched.pvp = nil
            for i = #matchedList, 1, -1 do
                if matchedList[i] == "raids" or matchedList[i] == "pvp" then
                    table.remove(matchedList, i)
                end
            end
        end
    end

    -- Guard [PVP]-prefixed Summon / Enchant / Lockbox / Crafting ads from cross-tagging PvP
    if matched.pvp and #bgsFound == 0 and (matched.summons or matched.enchanting or matched.lockboxes or matched.crafting) then
        matched.pvp = nil
        for i = #matchedList, 1, -1 do
            if matchedList[i] == "pvp" then table.remove(matchedList, i) end
        end
        if primaryCat == "pvp" then
            primaryCat = "other"
            primaryScore = 0
            primaryLogit = -1e9
            for cid, p in pairs(matched) do
                local lz = logits[cid] or 0
                if lz > primaryLogit then
                    primaryLogit = lz
                    primaryScore = p
                    primaryCat = cid
                end
            end
        end
    end

    -- Safety disambiguation: if Services matched strongly alongside Dungeons/Raids,
    -- make sure pure unpaid LFM isn't mislabeled as paid service
    if matched.services and analysis.isLFM and not analysis.hasGold
        and not string_find(analysis.lower, "hire")
        and not string_find(analysis.lower, "paying")
        and not string_find(analysis.lower, "tipping")
        and not string_find(analysis.lower, "service")
        and not string_find(analysis.lower, "lfw")
        and not string_find(analysis.lower, "wtb")
        and not string_find(analysis.lower, "wts") then
        matched.services = nil
        for i = #matchedList, 1, -1 do
            if matchedList[i] == "services" then table.remove(matchedList, i) end
        end
        if primaryCat == "services" then
            primaryCat = "other"
            primaryScore = 0
            primaryLogit = -1e9
            for cid, p in pairs(matched) do
                local lz = logits[cid] or 0
                if lz > primaryLogit then
                    primaryLogit = lz
                    primaryScore = p
                    primaryCat = cid
                end
            end
        end
    end

    if #matchedList == 0 then
        matched.other = 1.0
        table_insert(matchedList, "other")
        primaryCat = "other"
        primaryScore = 0.5
    end
    local roles = ExtractRoles(analysis.lower)
    local guildVibes = ExtractGuildVibe(analysis.lower)
    local isSummon, isPortal, isFoodWater, isMageOther, isMageBoost, isMageService =
        ExtractSummonSub(analysis.lower, analysis.senderClass, primaryCat, analysis.isLFM)
    local isWBuff, isLayer = ExtractBuffSub(analysis.lower)

    -- Route clear Mage services (food/water, portals, mage boosts, buffs) into the
    -- Summons & Mage Services category so they always appear on the Mage tab
    -- rather than leaking into Trade, Dungeons, or Other.
    if isMageService and not analysis.isLFM and #analysis.lootRules == 0
        and (primaryCat == "trade" or primaryCat == "dungeons" or primaryCat == "services" or primaryCat == "other")
        and (isAd or isPortal or isFoodWater or isMageOther or (scores.summons or 0) >= 0.45) then
        matched.summons = math_max(scores.summons or 0, 0.72)
        local hasSummonInList = false
        for i = #matchedList, 1, -1 do
            if matchedList[i] == "summons" then
                hasSummonInList = true
            elseif matchedList[i] == "trade" or matchedList[i] == "other"
                or (isMageOther and (matchedList[i] == "dungeons" or matchedList[i] == "services")) then
                table.remove(matchedList, i)
            end
        end
        matched.trade = nil
        matched.other = nil
        if isMageOther then
            matched.dungeons = nil
            matched.services = nil
        end
        if not hasSummonInList then
            table_insert(matchedList, "summons")
        end
        primaryCat = "summons"
        primaryScore = matched.summons
    end

    -- Compute dungeon / battleground level span for "Near My Level" filter
    local minLvl, maxLvl = nil, nil
    for _, dId in ipairs(dungeonsFound) do
        local d = QB.Data.DUNGEON_BY_ID[dId]
        if d then
            minLvl = minLvl and math_min(minLvl, d.minLvl) or d.minLvl
            maxLvl = maxLvl and math_max(maxLvl, d.maxLvl) or d.maxLvl
        end
    end
    if not minLvl and #bgsFound > 0 then
        for _, bgId in ipairs(bgsFound) do
            local bg = QB.Data.BG_BY_ID and QB.Data.BG_BY_ID[bgId]
            if bg and bg.minLvl and bg.maxLvl then
                minLvl = minLvl and math_min(minLvl, bg.minLvl) or bg.minLvl
                maxLvl = maxLvl and math_max(maxLvl, bg.maxLvl) or bg.maxLvl
            end
        end
    end

    local isPremade = string_find(analysis.lower, "%f[%w]premades?%f[%W]") ~= nil

    -- Check HR loot rule presence
    local hasHR = false
    for _, lr in ipairs(analysis.lootRules) do
        if lr.key == "hr" then hasHR = true; break end
    end

    local location, locations = ExtractLocation(
        rawText, analysis, primaryCat, channelBase, event, sender, isPortal, isSummon, dungeonsFound
    )

    return {
        analysis = analysis,
        vector = unitVec,
        vectorHits = vecHits,
        featList = featList,
        scores = scores,
        matched = matched,
        matchedList = matchedList,
        primary = primaryCat,
        confidence = primaryScore,
        adScore = adScore,
        isAd = isAd,
        reasons = reasonsByCat[primaryCat] or {},
        reasonsByCat = reasonsByCat,
        intent = intent,
        raids = raidsFound,
        dungeons = dungeonsFound,
        battlegrounds = bgsFound,
        isPremade = isPremade,
        minLvl = minLvl,
        maxLvl = maxLvl,
        roles = roles,
        guildVibes = guildVibes,
        isSummon = isSummon,
        isPortal = isPortal,
        isFoodWater = isFoodWater,
        isMageOther = isMageOther,
        isMageBoost = isMageBoost,
        isMageService = isMageService,
        isWBuff = isWBuff,
        isLayer = isLayer,
        hasHR = hasHR,
        isPaidService = matched.services ~= nil,
        location = location,
        locations = locations,
    }
end

---------------------------------------------------------------------------
-- Online Local User Feedback Learning (SavedVariables)
---------------------------------------------------------------------------

local LEARN_RATE = 0.40
local WEIGHT_CLAMP = 3.0

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function Classifier.ApplyFeedback(entry, targetCatId, targetBoardGroup)
    if not entry or not entry.result or not QB.db then return end
    QB.db.userWeights = QB.db.userWeights or {}

    local oldCat = entry.primary
    local feats = entry.result.featList or {}

    local function updateCat(catId, delta)
        if not catId or catId == "other" or catId == "all" then return end
        QB.db.userWeights[catId] = QB.db.userWeights[catId] or {}
        local umap = QB.db.userWeights[catId]
        for i = 1, #feats do
            local f = feats[i]
            -- Focus learning on meaningful words & bigrams (skip char-grams & universal __ structural flags)
            if f:sub(1, 1) ~= "#" and f:sub(1, 2) ~= "__" and #f >= 2 then
                local cur = umap[f] or 0
                umap[f] = Clamp(cur + delta, -WEIGHT_CLAMP, WEIGHT_CLAMP)
            end
        end
    end

    if oldCat and oldCat ~= targetCatId then
        updateCat(oldCat, -LEARN_RATE)
    end
    if targetCatId and targetCatId ~= "other" then
        updateCat(targetCatId, LEARN_RATE)
    end

    -- Re-classify entry immediately with updated weights & pin target category / board tab
    local newRes = Classifier.Classify(
        entry.rawText,
        entry.sender,
        entry.channelBase,
        entry.guid,
        entry.senderClass
    )
    if targetCatId then
        newRes.primary = targetCatId
        newRes.matched[targetCatId] = math_max(newRes.matched[targetCatId] or 0, 0.95)
        local present = false
        for i = 1, #newRes.matchedList do
            if newRes.matchedList[i] == targetCatId then present = true; break end
        end
        if not present then table_insert(newRes.matchedList, targetCatId) end
    end
    if targetBoardGroup == "summons" then
        newRes.isSummon = true
        newRes.isMageService = false
    elseif targetBoardGroup == "mage" then
        newRes.isMageService = true
        newRes.isSummon = false
    elseif targetBoardGroup then
        newRes.isSummon = false
        newRes.isMageService = false
    end
    entry.result = newRes
    entry.primary = newRes.primary
    entry.confidence = newRes.confidence
end

function Classifier.CountLearnedWeights()
    if not QB.db or not QB.db.userWeights then return 0 end
    local count = 0
    for _, umap in pairs(QB.db.userWeights) do
        for _ in pairs(umap) do count = count + 1 end
    end
    return count
end

function Classifier.ResetLearnedWeights()
    if QB.db then
        QB.db.userWeights = {}
    end
end

---------------------------------------------------------------------------
-- Hybrid Semantic + Substring Search for UI Search Box
---------------------------------------------------------------------------

function Classifier.SemanticSearchScore(query, entry)
    if not query or query == "" then return 1.0 end
    local qLower = QB.Normalize.Utf8Fold(query)
    local plainLower = entry.result and entry.result.analysis and entry.result.analysis.lower or ""
    local senderLower = entry.senderKey or ""
    local guildLower = entry.guildTag and QB.Normalize.Utf8Fold(entry.guildTag) or ""
    local locLabel = (QB.Store and QB.Store.FormatLocationLabel and QB.Store.FormatLocationLabel(entry)) or entry.location
    local locLower = locLabel and QB.Normalize.Utf8Fold(locLabel) or ""
    local allLocsLower = ""
    if entry.result and entry.result.locations and #entry.result.locations > 0 then
        allLocsLower = QB.Normalize.Utf8Fold(table.concat(entry.result.locations, " "))
    end

    -- 1. Direct substring match (highest priority)
    if plainLower:find(qLower, 1, true)
        or senderLower:find(qLower, 1, true)
        or guildLower:find(qLower, 1, true)
        or locLower:find(qLower, 1, true)
        or allLocsLower:find(qLower, 1, true) then
        return 1.0
    end

    -- 2. All query words matched directly (UTF-8 aware)
    local qTokens = {}
    local allWordsHit = true
    for w in string.gmatch(qLower, "[%w\128-\255]+") do
        table_insert(qTokens, w)
        if not plainLower:find(w, 1, true)
            and not senderLower:find(w, 1, true)
            and not locLower:find(w, 1, true)
            and not allLocsLower:find(w, 1, true) then
            allWordsHit = false
        end
    end
    if #qTokens > 0 and allWordsHit then
        return 0.92
    end

    -- 3. Semantic 24-dim vector similarity match (e.g., "open locked chest" -> "Rogue LFW junkboxes")
    if #qTokens > 0 and entry.result and entry.result.vectorHits and entry.result.vectorHits > 0 then
        local qVec, qHits = ComputeUnitVector(qTokens)
        if qHits > 0 then
            local sim = Classifier.CosineSimilarity(qVec, entry.result.vector)
            if sim >= 0.58 then
                return sim * 0.85
            end
        end
    end

    return 0
end
