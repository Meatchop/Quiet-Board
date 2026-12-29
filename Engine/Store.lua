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
        existing.location = result.location or existing.location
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
        location = result.location,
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

function Store.FormatLocationLabel(entry)
    if not entry then return nil end
    if entry.location and entry.location ~= "" then
        return entry.location
    end
    if entry.result and entry.result.location and entry.result.location ~= "" then
        return entry.result.location
    end
    if QB.SafeAPI and QB.SafeAPI.GetSenderZone and entry.senderKey then
        return QB.SafeAPI.GetSenderZone(entry.senderKey)
    end
    return nil
end

function Store.FormatActivityLabel(entry)
    if not entry then return "General" end
    local res = entry.result
    if not res then return "General" end

    if res.raids and #res.raids > 0 and (entry.primary == "raids" or res.matched.raids) then
        local r = QB.Data.RAID_BY_ID[res.raids[1]]
        local base = (r and r.short) or "Raid"
        local suffix = ""
        if res.analysis and res.analysis.isUrgent and res.analysis.urgentLabel then
            suffix = " · " .. res.analysis.urgentLabel
        elseif res.analysis and res.analysis.lootRules and #res.analysis.lootRules > 0 then
            suffix = " · " .. res.analysis.lootRules[1].label
        end
        if Store.IsEntryRaidSaved(entry) then
            return base .. suffix .. " |cFFFF4040(Saved)|r"
        end
        return base .. suffix
    end

    if entry.primary == "services" or res.isPaidService then
        local base = "Service"
        if res.roles and res.roles.tank and res.roles.heal then base = "Tank / Heal Service"
        elseif res.roles and res.roles.tank then base = "Tank Service"
        elseif res.roles and res.roles.heal then base = "Healer Service" end
        if res.intent == "SEEK" then return base .. " · Seeking" end
        return base
    end

    if res.dungeons and #res.dungeons > 0 and (entry.primary == "dungeons" or res.matched.dungeons) then
        local d = QB.Data.DUNGEON_BY_ID[res.dungeons[1]]
        return (d and d.name) or "Dungeon"
    end

    if entry.primary == "pvp" or (res.battlegrounds and #res.battlegrounds > 0 and res.matched.pvp) then
        local base = "PvP / BG"
        if res.battlegrounds and #res.battlegrounds > 0 then
            local bg = QB.Data.BG_BY_ID and QB.Data.BG_BY_ID[res.battlegrounds[1]]
            if bg then base = bg.name end
        end
        if res.analysis and res.analysis.isUrgent and res.analysis.urgentLabel then
            return base .. " · " .. res.analysis.urgentLabel
        elseif res.isPremade then
            return base .. " · Premade"
        end
        return base
    end

    if entry.primary == "guilds" then
        local base = entry.guildTag and ("<" .. entry.guildTag .. ">") or "Guild"
        local gv = res.guildVibes or {}
        if gv.semihc then return base .. " · Semi-HC"
        elseif gv.hardcore then return base .. " · Hardcore"
        elseif gv.pvp then return base .. " · PvP"
        elseif gv.casual then return base .. " · Casual" end
        return base
    end

    if entry.primary == "summons" then
        local base = (res.isPortal and not res.isSummon) and "Portals & Food" or "Summons"
        if res.intent == "SEEK" then return base .. " · Seeking" end
        return base
    end

    if entry.primary == "buffs" then
        if res.isWBuff and res.isLayer then return "World Buff · Layer"
        elseif res.isLayer then return "Layer Swap"
        else return "World Buff" end
    end

    if entry.primary == "trade" then
        if res.intent == "SEEK" then return "Trade · WTB"
        elseif res.intent == "OFFER" then return "Trade · WTS"
        else return "Trade" end
    end

    local catMeta = QB.Data.CATEGORY_BY_ID[entry.primary]
    local label = (catMeta and catMeta.label) or "General"
    if res.intent == "SEEK" and (entry.primary == "enchanting" or entry.primary == "lockboxes" or entry.primary == "crafting") then
        return label .. " · Seeking"
    end
    return label
end

function Store.Query(filterState)
    local fs = filterState or {}
    local tab = fs.tab or "all"
    local tabDef = QB.Data.NATIVE_TAB_BY_ID and QB.Data.NATIVE_TAB_BY_ID[tab]
    local allowedCats = tabDef and tabDef.categories or nil
    local subCat = fs.subCat or "all"
    local raidId = fs.raidId or "all"
    local dungeonId = fs.dungeonId or "all"
    local intent = fs.intent or "all"
    local svcRole = fs.svcRole or "all"
    local summonSub = fs.summonSub or "all"
    local guildVibe = fs.guildVibe or "all"
    local search = fs.search or ""
    local sortKey = fs.sortKey or "age"
    local sortAsc = (fs.sortAsc ~= false)

    local playerLvl = QB.SafeAPI.GetPlayerLevel()

    local results = {}
    for i = 1, #Store.entryList do
        local e = Store.entryList[i]
        local res = e.result
        local pass = true

        -- 1. Bottom Tab group scope
        if allowedCats then
            local hit = allowedCats[e.primary] == true
            if not hit and res and res.matched then
                for cid in pairs(res.matched) do
                    if allowedCats[cid] then hit = true; break end
                end
            end
            if not hit then pass = false end
        end

        -- 2. Filter dropdown subtype category
        if pass and subCat ~= "all" then
            if not (res and (res.matched[subCat] or e.primary == subCat)) then
                pass = false
            end
        end

        -- 3. Contextual Filter dropdown rules
        if pass and res then
            if fs.favOnly and not Store.IsFavorite(e.senderKey) then pass = false end

            if pass and intent ~= "all" then
                if res.intent ~= intent then pass = false end
            end

            if pass and raidId ~= "all" then
                if raidId == "dungeons_only" then
                    if not (res.matched.dungeons or e.primary == "dungeons") then pass = false end
                elseif raidId == "pvp_only" then
                    if not (res.matched.pvp or e.primary == "pvp") then pass = false end
                elseif string.sub(raidId, 1, 3) == "bg_" then
                    local wantBg = string.sub(raidId, 4)
                    local hit = false
                    for j = 1, #(res.battlegrounds or {}) do
                        if res.battlegrounds[j] == wantBg then hit = true; break end
                    end
                    if not hit then pass = false end
                else
                    local hit = false
                    for j = 1, #(res.raids or {}) do
                        if res.raids[j] == raidId then hit = true; break end
                    end
                    if not hit then pass = false end
                end
            end

            if pass and dungeonId ~= "all" then
                local hit = false
                for j = 1, #(res.dungeons or {}) do
                    if res.dungeons[j] == dungeonId then hit = true; break end
                end
                if not hit then pass = false end
            end

            if pass and fs.needTank and not (res.roles and res.roles.tank) then pass = false end
            if pass and fs.needHeal and not (res.roles and res.roles.heal) then pass = false end
            if pass and fs.hideHR and res.hasHR then pass = false end
            if pass and fs.hideSaved and Store.IsEntryRaidSaved(e) then pass = false end
            if pass and fs.hidePaid and res.isPaidService then pass = false end

            if pass and fs.nearLevel then
                if res.minLvl and res.maxLvl then
                    if playerLvl < (res.minLvl - 3) or playerLvl > (res.maxLvl + 4) then
                        pass = false
                    end
                end
            end

            if pass and svcRole ~= "all" then
                if svcRole == "tank" and not (res.roles and res.roles.tank) then pass = false end
                if svcRole == "heal" and not (res.roles and res.roles.heal) then pass = false end
            end

            if pass and summonSub ~= "all" then
                if summonSub == "summon" and not res.isSummon then pass = false end
                if summonSub == "portal" and not res.isPortal then pass = false end
            end

            if pass and guildVibe ~= "all" then
                local gv = res.guildVibes or {}
                if not gv[guildVibe] then pass = false end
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
            table_insert(results, {
                entry = e,
                searchScore = searchScore,
                fav = Store.IsFavorite(e.senderKey),
                activity = Store.FormatActivityLabel(e),
                location = Store.FormatLocationLabel(e) or "",
            })
        end
    end

    table_sort(results, function(a, b)
        if search ~= "" and math.abs(a.searchScore - b.searchScore) > 0.05 then
            return a.searchScore > b.searchScore
        end
        if sortKey == "age" and a.fav ~= b.fav then
            return a.fav
        end
        if sortKey == "sender" then
            if a.entry.senderKey ~= b.entry.senderKey then
                if sortAsc then return a.entry.senderKey < b.entry.senderKey
                else return a.entry.senderKey > b.entry.senderKey end
            end
        elseif sortKey == "activity" then
            local la, lb = string_lower(a.activity), string_lower(b.activity)
            if la ~= lb then
                if sortAsc then return la < lb else return la > lb end
            end
        elseif sortKey == "location" then
            local la, lb = string_lower(a.location), string_lower(b.location)
            if (la == "") ~= (lb == "") then
                return la ~= "" -- always keep unknown locations at the bottom
            end
            if la ~= lb then
                if sortAsc then return la < lb else return la > lb end
            end
        end
        -- Default: newest first when sortAsc == true on age
        if sortKey == "age" and not sortAsc then
            return a.entry.lastSeen < b.entry.lastSeen
        end
        return a.entry.lastSeen > b.entry.lastSeen
    end)

    local out = {}
    for i = 1, #results do
        out[i] = results[i].entry
    end
    return out
end
