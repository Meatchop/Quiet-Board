local _, QB = ...

local Deduper = {}
QB.Deduper = Deduper

local table_insert = table.insert
local table_remove = table.remove

---------------------------------------------------------------------------
-- lineID Ring-Buffer Decision Cache (Multi-ChatFrame Safety)
---------------------------------------------------------------------------

local LINE_CACHE_SIZE = 256
local lineCache = {}      -- [lineID] = boolean (true = hide, false = show)
local lineOrder = {}      -- ring queue of lineIDs
local lineHead = 1

function Deduper.GetLineDecision(lineID)
    if not lineID then return nil end
    return lineCache[lineID]
end

function Deduper.SetLineDecision(lineID, shouldHide)
    if not lineID then return end
    if lineCache[lineID] == nil then
        local oldId = lineOrder[lineHead]
        if oldId ~= nil then
            lineCache[oldId] = nil
        end
        lineOrder[lineHead] = lineID
        lineHead = (lineHead % LINE_CACHE_SIZE) + 1
    end
    lineCache[lineID] = shouldHide and true or false
end

---------------------------------------------------------------------------
-- Per-Sender & Cross-Alt Semantic History
---------------------------------------------------------------------------

local MAX_SENDER_HISTORY = 4
local senderHistory = {}  -- [senderKey] = { { time, hash, tokenSet, vector, vectorHits, primary, isUrgent, shortCount } }
local syndicateHistory = {} -- array of { time, hash, vector, vectorHits, primary, senderKey, altSenders = {}, key }

function Deduper.Reset()
    lineCache = {}
    lineOrder = {}
    lineHead = 1
    senderHistory = {}
    syndicateHistory = {}
end

function Deduper.Prune(now)
    local db = QB.db or QB.DEFAULTS
    local cooldown = db.dedupeCooldown or 600
    local altWindow = db.crossAltWindow or 90

    for senderKey, hist in pairs(senderHistory) do
        for i = #hist, 1, -1 do
            if (now - hist[i].time) > cooldown then
                table_remove(hist, i)
            end
        end
        if #hist == 0 then
            senderHistory[senderKey] = nil
        end
    end

    for i = #syndicateHistory, 1, -1 do
        if (now - syndicateHistory[i].time) > altWindow then
            table_remove(syndicateHistory, i)
        end
    end
end

-- Evaluates whether a classified public message is a repeat.
-- Returns:
--   isRepeat (boolean)
--   reason   (string: "exact" | "semantic" | "jaccard" | "short_flood" | "cross_alt" | "delta_bypass" | "unique" | "short_exempt")
--   meta     (table: { similarity, syndicateKey, altCount })
function Deduper.Check(senderKey, result, now)
    local db = QB.db or QB.DEFAULTS
    local analysis = result.analysis
    local cooldown = db.dedupeCooldown or 600
    local semThresh = db.semanticThreshold or 0.86
    local jacThresh = db.jaccardThreshold or 0.78
    local minChars = db.minDedupeChars or 16

    local hist = senderHistory[senderKey]
    if not hist then
        hist = {}
        senderHistory[senderKey] = hist
    end

    -- 1. Short casual message guard (exempt short chat like "thanks", "lol", "inv"
    --    unless the exact same short text is spammed >= 3 times within 15 seconds)
    if analysis.nonLinkLen < minChars and analysis.linkInfo.count == 0 then
        local recentSame = 0
        for i = 1, #hist do
            local h = hist[i]
            if h.hash == analysis.hash and (now - h.time) <= 15 then
                recentSame = recentSame + 1
            end
        end
        table_insert(hist, {
            time = now,
            hash = analysis.hash,
            tokenSet = analysis.tokenSet,
            vector = result.vector,
            vectorHits = result.vectorHits,
            primary = result.primary,
            isUrgent = analysis.isUrgent,
        })
        if #hist > MAX_SENDER_HISTORY then table_remove(hist, 1) end

        if recentSame >= 2 then
            return true, "short_flood", { similarity = 1.0 }
        end
        return false, "short_exempt", { similarity = 0 }
    end

    -- 2. Same-sender check within cooldown
    local matchedHist = nil
    local matchReason = nil
    local bestSim = 0

    for i = #hist, 1, -1 do
        local h = hist[i]
        if (now - h.time) <= cooldown then
            if h.hash == analysis.hash then
                matchedHist = h
                matchReason = "exact"
                bestSim = 1.0
                break
            end

            -- 24-dim semantic vector cosine similarity (catches reworded repeat ads!)
            if result.vectorHits >= 2 and h.vectorHits >= 2 then
                local cos = QB.Classifier.CosineSimilarity(result.vector, h.vector)
                if cos >= semThresh and cos > bestSim then
                    -- Guard against merging two different raids or two different dungeons
                    local sameInstance = true
                    if result.primary == "raids" and h.primary == "raids" and #result.raids > 0 and h.raids and #h.raids > 0 then
                        sameInstance = (result.raids[1] == h.raids[1])
                    elseif result.primary == "dungeons" and h.primary == "dungeons" and #result.dungeons > 0 and h.dungeons and #h.dungeons > 0 then
                        sameInstance = (result.dungeons[1] == h.dungeons[1])
                    end
                    if sameInstance then
                        matchedHist = h
                        matchReason = "semantic"
                        bestSim = cos
                    end
                end
            end

            -- Token Jaccard overlap (catches punctuation/icon/spot-number tweaks)
            local jac = QB.Normalize.Jaccard(analysis.tokenSet, h.tokenSet)
            if jac >= jacThresh and jac > bestSim then
                matchedHist = h
                matchReason = "jaccard"
                bestSim = jac
            end
        end
    end

    if matchedHist then
        -- Meaningful-delta bypass: allow raid/dungeon LFM through once when shifting into urgent final fill
        if db.deltaBypass and result.intent == "GROUP_LFM" and analysis.isUrgent and not matchedHist.isUrgent then
            matchedHist.time = now
            matchedHist.isUrgent = true
            matchedHist.hash = analysis.hash
            matchedHist.tokenSet = analysis.tokenSet
            matchedHist.vector = result.vector
            return false, "delta_bypass", { similarity = bestSim }
        end

        -- Refresh timestamp on matched history record
        matchedHist.time = now
        return true, matchReason, { similarity = bestSim }
    end

    -- Record fresh message for this sender
    table_insert(hist, {
        time = now,
        hash = analysis.hash,
        tokenSet = analysis.tokenSet,
        vector = result.vector,
        vectorHits = result.vectorHits,
        primary = result.primary,
        isUrgent = analysis.isUrgent,
        raids = result.raids,
        dungeons = result.dungeons,
    })
    if #hist > MAX_SENDER_HISTORY then
        table_remove(hist, 1)
    end

    -- 3. Optional cross-alt syndicate dedupe (only long OFFER/RECRUIT ads >= 35 chars)
    if db.crossAltDedupe and analysis.nonLinkLen >= 35 and (result.intent == "OFFER" or result.intent == "RECRUIT") then
        local altWindow = db.crossAltWindow or 90
        for i = #syndicateHistory, 1, -1 do
            local s = syndicateHistory[i]
            if (now - s.time) <= altWindow and s.primary == result.primary and s.senderKey ~= senderKey then
                local isSame = (s.hash == analysis.hash)
                local sim = isSame and 1.0 or 0
                if not isSame and result.vectorHits >= 3 and s.vectorHits >= 3 then
                    sim = QB.Classifier.CosineSimilarity(result.vector, s.vector)
                    if sim >= 0.92 then isSame = true end
                end
                if isSame then
                    s.time = now
                    s.altSenders[senderKey] = true
                    local altCount = 0
                    for _ in pairs(s.altSenders) do altCount = altCount + 1 end
                    return true, "cross_alt", {
                        similarity = sim,
                        syndicateKey = s.key,
                        altCount = altCount,
                    }
                end
            end
        end

        local synKey = "syn:" .. tostring(result.primary) .. ":" .. tostring(analysis.hash)
        local alts = {}
        alts[senderKey] = true
        table_insert(syndicateHistory, {
            time = now,
            hash = analysis.hash,
            vector = result.vector,
            vectorHits = result.vectorHits,
            primary = result.primary,
            senderKey = senderKey,
            altSenders = alts,
            key = synKey,
        })
        if #syndicateHistory > 64 then
            table_remove(syndicateHistory, 1)
        end
    end

    return false, "unique", { similarity = 0 }
end
