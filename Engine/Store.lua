local _, QB = ...

local Store = {}
QB.Store = Store

local table_insert = table.insert
local table_remove = table.remove
local table_sort   = table.sort
local string_lower = string.lower
local string_gmatch = string.gmatch

---------------------------------------------------------------------------
-- Live State
---------------------------------------------------------------------------

Store.entries = {}       -- [key] = entry
Store.entryList = {}     -- array mirror for fast iteration
Store.blockedCount = 0
Store.totalProcessed = 0
Store.whisperedAt = {}   -- [senderKey] = GetTime()
Store.mutedSession = {}  -- [senderKey] = displayName

local listeners = {}
function Store.Subscribe(fn)
    table_insert(listeners, fn)
end

function Store.Notify()
    for i = 1, #listeners do
        pcall(listeners[i])
    end
end

function Store.ClearAll()
    Store.entries = {}
    Store.entryList = {}
    Store.Notify()
end

---------------------------------------------------------------------------
-- Muting, Favorites, Whisper Memory
---------------------------------------------------------------------------

function Store.IsMuted(senderKey)
    if not senderKey then return false end
    if Store.mutedSession[senderKey] then return true end
    if QB.db and QB.db.muted and QB.db.muted[senderKey] then return true end
    return false
end

function Store.MuteSender(senderKey, displayName, permanent)
    if not senderKey then return end
    if permanent and QB.db then
        QB.db.muted = QB.db.muted or {}
        QB.db.muted[senderKey] = {
            name = displayName or senderKey,
            added = QB.SafeAPI.Epoch(),
        }
    else
        Store.mutedSession[senderKey] = displayName or senderKey
    end
    -- Purge existing listings from this muted sender immediately
    for i = #Store.entryList, 1, -1 do
        local e = Store.entryList[i]
        if e.senderKey == senderKey then
            Store.entries[e.key] = nil
            table_remove(Store.entryList, i)
        end
    end
    Store.Notify()
end

function Store.UnmuteSender(senderKey)
    if not senderKey then return end
    Store.mutedSession[senderKey] = nil
    if QB.db and QB.db.muted then
        QB.db.muted[senderKey] = nil
    end
    Store.Notify()
end

function Store.IsFavorite(senderKey)
    return (QB.db and QB.db.favorites and senderKey and QB.db.favorites[senderKey]) and true or false
end

function Store.ToggleFavorite(senderKey, displayName)
    if not senderKey or not QB.db then return false end
    QB.db.favorites = QB.db.favorites or {}
    if QB.db.favorites[senderKey] then
        QB.db.favorites[senderKey] = nil
        Store.Notify()
        return false
    else
        QB.db.favorites[senderKey] = displayName or senderKey
        Store.Notify()
        return true
    end
end

function Store.MarkWhispered(sender, now)
    local key = QB.SafeAPI.SenderKey(sender)
    if not key then return end
    Store.whisperedAt[key] = now or QB.SafeAPI.Now()
    Store.Notify()
end

function Store.GetWhisperedAge(senderKey, now)
    local t = senderKey and Store.whisperedAt[senderKey]
    if not t then return nil end
    return (now or QB.SafeAPI.Now()) - t
end

---------------------------------------------------------------------------
-- Optional Passive Sample Logger (for Tools/train_model.py)
---------------------------------------------------------------------------

local MAX_CAPTURED_SAMPLES = 1500

function Store.CaptureSample(rawText, senderClass, channelBase, primaryCat)
    local db = QB.db
    if not db or not db.captureSamples then return end
    db.capturedSamples = db.capturedSamples or {}
    if #db.capturedSamples >= MAX_CAPTURED_SAMPLES then
        table_remove(db.capturedSamples, 1)
    end
    table_insert(db.capturedSamples, {
        t = QB.SafeAPI.Epoch(),
        ch = channelBase or "",
        cl = senderClass or "",
        cat = primaryCat or "other",
        msg = rawText,
    })
end

---------------------------------------------------------------------------
-- Upsert Listing (One Clean Row per Sender + Primary Category or Syndicate)
---------------------------------------------------------------------------

function Store.Upsert(sender, senderKey, guid, channelBase, rawText, result, dedupeReason, dedupeMeta, now)
    local key
    if dedupeReason == "cross_alt" and dedupeMeta and dedupeMeta.syndicateKey then
        key = dedupeMeta.syndicateKey
    else
        key = senderKey .. ":" .. (result.primary or "other")
    end

    local existing = Store.entries[key]
    if existing then
        existing.sender = sender
        existing.senderShort = QB.SafeAPI.ShortName(sender) or sender
        existing.senderKey = senderKey
        existing.guid = guid or existing.guid
        existing.senderClass = result.analysis.senderClass or existing.senderClass
        existing.channelBase = channelBase or existing.channelBase
        existing.rawText = rawText
        existing.guildTag = result.analysis.guildTag or existing.guildTag
        existing.result = result
        existing.primary = result.primary
        existing.confidence = result.confidence
        existing.lastSeen = now
        existing.repostCount = existing.repostCount + 1
        existing.lastDedupeReason = dedupeReason
        existing.lastDedupeSim = dedupeMeta and dedupeMeta.similarity or 0
        if dedupeMeta and dedupeMeta.altCount and dedupeMeta.altCount > 1 then
            existing.altCount = dedupeMeta.altCount
        end
        if dedupeReason == "delta_bypass" then
            existing.isUrgentHighlight = true
        end
        Store.Notify()
        return existing, false
    end

    local entry = {
        key = key,
        sender = sender,
        senderShort = QB.SafeAPI.ShortName(sender) or sender,
        senderKey = senderKey,
        guid = guid,
        senderClass = result.analysis.senderClass,
        channelBase = channelBase or "Channel",
        rawText = rawText,
        guildTag = result.analysis.guildTag,
        result = result,
        primary = result.primary,
        confidence = result.confidence,
        firstSeen = now,
        lastSeen = now,
        repostCount = 1,
        altCount = (dedupeMeta and dedupeMeta.altCount) or 1,
        lastDedupeReason = dedupeReason,
        lastDedupeSim = dedupeMeta and dedupeMeta.similarity or 0,
        isUrgentHighlight = result.analysis.isUrgent and true or false,
    }
    Store.entries[key] = entry
    table_insert(Store.entryList, entry)
    Store.Notify()
    return entry, true
end

---------------------------------------------------------------------------
-- TTL Expiration & Pruning
---------------------------------------------------------------------------

function Store.Prune(now)
    now = now or QB.SafeAPI.Now()
    local ttl = (QB.db and QB.db.listingTTL) or 720
    local removed = 0
    for i = #Store.entryList, 1, -1 do
        local e = Store.entryList[i]
        if (now - e.lastSeen) > ttl then
            Store.entries[e.key] = nil
            table_remove(Store.entryList, i)
            removed = removed + 1
        end
    end
    QB.Deduper.Prune(now)
    if removed > 0 then
        Store.Notify()
    end
    return removed
end

---------------------------------------------------------------------------
-- Category Counts & Query / Filter Engine
---------------------------------------------------------------------------

function Store.GetCategoryCounts()
    local counts = { all = #Store.entryList }
    for i = 1, #QB.Data.CATEGORIES do
        local cid = QB.Data.CATEGORIES[i].id
        if cid ~= "all" then counts[cid] = 0 end
    end
    for i = 1, #Store.entryList do
        local e = Store.entryList[i]
        local res = e.result
        if res and res.matched then
            for cid in pairs(res.matched) do
                if counts[cid] ~= nil then
                    counts[cid] = counts[cid] + 1
                end
            end
        elseif counts[e.primary] ~= nil then
            counts[e.primary] = counts[e.primary] + 1
        end
    end
    return counts
end

function Store.IsEntryRaidSaved(entry)
    local res = entry and entry.result
    if not res or not res.raids or #res.raids == 0 then return false end
    for i = 1, #res.raids do
        local raidInfo = QB.Data.RAID_BY_ID[res.raids[i]]
        if raidInfo and QB.SafeAPI.IsInstanceSaved(raidInfo.savedMatch or raidInfo.name) then
            return true
        end
    end
    return false
end

-- filterState = { category = "all", sub = { [chipId] = true }, search = "", exclude = "" }
function Store.Query(filterState)
    local cat = (filterState and filterState.category) or "all"
    local sub = (filterState and filterState.sub) or {}
    local search = (filterState and filterState.search) or ""
    local exclude = (filterState and filterState.exclude) or ""

    local playerLvl = QB.SafeAPI.GetPlayerLevel()
    local excludeTerms = {}
    if exclude ~= "" then
        for ex in string_gmatch(string_lower(exclude), "[^,%s]+") do
            if ex ~= "" then table_insert(excludeTerms, ex) end
        end
    end

    -- Check if any raid-specific sub-chip is active (OR across selected raids)
    local selectedRaids = {}
    local hasRaidSub = false
    for k, v in pairs(sub) do
        if v and k:sub(1, 5) == "raid_" then
            selectedRaids[k:sub(6)] = true
            hasRaidSub = true
        end
    end

    local results = {}
    for i = 1, #Store.entryList do
        local e = Store.entryList[i]
        local res = e.result
        local pass = true

        -- 1. Category match (multi-tag aware)
        if cat ~= "all" then
            if not (res and (res.matched[cat] or e.primary == cat)) then
                pass = false
            end
        end

        -- 2. Exclude terms
        if pass and #excludeTerms > 0 then
            local lower = res and res.analysis and res.analysis.lower or ""
            for j = 1, #excludeTerms do
                if lower:find(excludeTerms[j], 1, true) then
                    pass = false
                    break
                end
            end
        end

        -- 3. Contextual sub-filters
        if pass and res then
            if sub.fav and not Store.IsFavorite(e.senderKey) then pass = false end

            if pass and (sub.offer or sub.seek) then
                local wantOffer = sub.offer and (res.intent == "OFFER")
                local wantSeek  = sub.seek and (res.intent == "SEEK")
                if not (wantOffer or wantSeek) then pass = false end
            end

            if pass and hasRaidSub then
                local hit = false
                for j = 1, #res.raids do
                    if selectedRaids[res.raids[j]] then hit = true; break end
                end
                if not hit then pass = false end
            end

            if pass and sub.need_tank and not (res.roles and res.roles.tank) then pass = false end
            if pass and sub.need_heal and not (res.roles and res.roles.heal) then pass = false end
            if pass and sub.hide_hr and res.hasHR then pass = false end
            if pass and sub.hide_saved and Store.IsEntryRaidSaved(e) then pass = false end
            if pass and sub.hide_paid and res.isPaidService then pass = false end

            if pass and sub.near_level then
                if res.minLvl and res.maxLvl then
                    if playerLvl < (res.minLvl - 3) or playerLvl > (res.maxLvl + 4) then
                        pass = false
                    end
                end
            end

            if pass and (sub.svc_tank or sub.svc_heal) then
                local wantT = sub.svc_tank and res.roles and res.roles.tank
                local wantH = sub.svc_heal and res.roles and res.roles.heal
                if not (wantT or wantH) then pass = false end
            end

            if pass and (sub.sub_summon or sub.sub_portal) then
                local wantS = sub.sub_summon and res.isSummon
                local wantP = sub.sub_portal and res.isPortal
                if not (wantS or wantP) then pass = false end
            end

            if pass and (sub.sub_wbuff or sub.sub_layer) then
                local wantW = sub.sub_wbuff and res.isWBuff
                local wantL = sub.sub_layer and res.isLayer
                if not (wantW or wantL) then pass = false end
            end

            if pass and (sub.vibe_casual or sub.vibe_semihc or sub.vibe_hardcore or sub.vibe_pvp) then
                local gv = res.guildVibes or {}
                local hit = (sub.vibe_casual and gv.casual)
                    or (sub.vibe_semihc and gv.semihc)
                    or (sub.vibe_hardcore and gv.hardcore)
                    or (sub.vibe_pvp and gv.pvp)
                if not hit then pass = false end
            end
        end

        -- 4. Hybrid text + semantic search
        local searchScore = 1.0
        if pass and search ~= "" then
            searchScore = QB.Classifier.SemanticSearchScore(search, e)
            if searchScore <= 0 then
                pass = false
            end
        end

        if pass then
            table_insert(results, { entry = e, searchScore = searchScore, fav = Store.IsFavorite(e.senderKey) })
        end
    end

    -- Sort: Favorites first (unless searching), then search relevance, then newest lastSeen
    table_sort(results, function(a, b)
        if search ~= "" and math.abs(a.searchScore - b.searchScore) > 0.05 then
            return a.searchScore > b.searchScore
        end
        if a.fav ~= b.fav then
            return a.fav
        end
        return a.entry.lastSeen > b.entry.lastSeen
    end)

    local out = {}
    for i = 1, #results do
        out[i] = results[i].entry
    end
    return out
end
