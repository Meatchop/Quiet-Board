local _, QB = ...

local ChatHook = {}
QB.ChatHook = ChatHook

local pcall = pcall

local EVENT_TO_CHAN_KEY = {
    CHAT_MSG_CHANNEL = "CHANNEL",
    CHAT_MSG_YELL    = "YELL",
    CHAT_MSG_SAY     = "SAY",
}

local function ResolveCategoryPolicy(result)
    local policies = (QB.db and QB.db.policies) or QB.DEFAULTS.policies
    local group = (QB.Data and QB.Data.ResolveBoardGroup) and QB.Data.ResolveBoardGroup(result) or "other"

    -- Hybrid summon + mage ad: respect ALWAYS_SHOW first, then BOARD_ONLY across both groups
    if result and result.primary == "summons" and result.isSummon and result.isMageService then
        local pSumm = policies.summons or "DEDUPE"
        local pMage = policies.mage or "DEDUPE"
        if pSumm == "ALWAYS_SHOW" or pMage == "ALWAYS_SHOW" then
            return "ALWAYS_SHOW", group
        elseif pSumm == "BOARD_ONLY" or pMage == "BOARD_ONLY" then
            return "BOARD_ONLY", group
        end
        return "DEDUPE", group
    end

    local policy = policies[group] or "DEDUPE"
    if group == "other" and policy == "BOARD_ONLY" then
        policy = "DEDUPE"
    end
    return policy, group
end

-- Core processing function (also directly callable by Test/DryRun.lua)
-- Returns: shouldHide (boolean), debugInfo (table)
function ChatHook.ProcessPublicMessage(event, rawText, sender, channelBase, lineID, guid, overrideClass, nowOverride)
    local Safe = QB.SafeAPI
    local db = QB.db
    if not db then return false, { skipped = "no_db" } end

    -- Fail-open on lockdown or secret payload values
    if Safe.InChatLockdown() then
        return false, { skipped = "lockdown" }
    end

    local text = Safe.PlainStr(rawText)
    local who = Safe.PlainStr(sender)
    if not text or not who then
        return false, { skipped = "secret_or_empty" }
    end

    local chanKey = EVENT_TO_CHAN_KEY[event]
    if not chanKey or not db.channels[chanKey] then
        return false, { skipped = "channel_disabled" }
    end

    local lid = Safe.PlainNum(lineID)
    if lid then
        local cached = QB.Deduper.GetLineDecision(lid)
        if cached ~= nil then
            return cached, { cached = true, hide = cached }
        end
    end

    -- Never filter self, party, raid, guild, or friends (always let through)
    if Safe.IsExemptSender(who) then
        if lid then QB.Deduper.SetLineDecision(lid, false) end
        return false, { skipped = "exempt_roster" }
    end

    local senderKey = Safe.SenderKey(who)
    if not senderKey then
        return false, { skipped = "invalid_sender" }
    end

    -- Local Mute List: hide immediately from both chat and board
    if QB.Store.IsMuted(senderKey) then
        QB.Store.blockedCount = QB.Store.blockedCount + 1
        QB.Store.Notify()
        if lid then QB.Deduper.SetLineDecision(lid, true) end
        return true, { muted = true }
    end

    local now = nowOverride or Safe.Now()
    local chanDisplay = Safe.PlainStr(channelBase)
    if not chanDisplay then
        if event == "CHAT_MSG_YELL" then chanDisplay = "Yell"
        elseif event == "CHAT_MSG_SAY" then chanDisplay = "Say"
        else chanDisplay = "Channel" end
    end

    local result = QB.Classifier.Classify(text, who, chanDisplay, guid, overrideClass, event)
    local isRepeat, dedupeReason, dedupeMeta = QB.Deduper.Check(senderKey, result, now)
    QB.Store.totalProcessed = QB.Store.totalProcessed + 1

    -- Index into the live board (skip tiny casual non-ad lines like "thanks" / "lol")
    local indexedEntry = nil
    local shouldIndex = (result.primary ~= "other")
        or (result.analysis.nonLinkLen >= (db.minDedupeChars or 16))
        or (result.analysis.linkInfo.count > 0)

    if shouldIndex then
        indexedEntry = QB.Store.Upsert(who, senderKey, guid, chanDisplay, text, result, dedupeReason, dedupeMeta, now)
        if indexedEntry then
            QB.Watchlist.Check(indexedEntry, now)
        end
        QB.Store.CaptureSample(text, result.analysis.senderClass, chanDisplay, result.primary)
    end

    -- Determine chat visibility based on Pause state + Per-Tab Policy + Dedupe
    local shouldHide = false
    local policy, boardGroup = ResolveCategoryPolicy(result)

    if not db.paused then
        if policy == "ALWAYS_SHOW" then
            shouldHide = false
        elseif policy == "BOARD_ONLY" then
            -- Silence mode: hide confirmed ads on the very first post for the 5 board tabs;
            -- never silence Other (LFM, buffs, general chat) on first post
            if boardGroup ~= "other" and result.isAd then
                shouldHide = true
            elseif isRepeat then
                shouldHide = true
            end
        else -- "DEDUPE" (Quiet: Show Once, hide repeats)
            if isRepeat then
                shouldHide = true
            end
        end
    end

    if shouldHide then
        QB.Store.blockedCount = QB.Store.blockedCount + 1
        if not indexedEntry then
            QB.Store.Notify()
        end
    end

    if lid then
        QB.Deduper.SetLineDecision(lid, shouldHide)
    end

    return shouldHide, {
        hide = shouldHide,
        policy = policy,
        primary = result.primary,
        confidence = result.confidence,
        intent = result.intent,
        isRepeat = isRepeat,
        dedupeReason = dedupeReason,
        similarity = dedupeMeta and dedupeMeta.similarity or 0,
        entry = indexedEntry,
    }
end

---------------------------------------------------------------------------
-- Blizzard ChatFrame Event Filter Callback (Never touches Party/Raid/Guild)
---------------------------------------------------------------------------

local function OnChatFilter(_, event, msg, sender, _, _, _, _, _, _, channelBaseName, _, lineID, guid)
    local ok, shouldHide = pcall(
        ChatHook.ProcessPublicMessage,
        event, msg, sender, channelBaseName, lineID, guid, nil, nil
    )
    if not ok then
        return false -- always fail-open so chat is never broken
    end
    return shouldHide == true
end

local installed = false

function ChatHook.Install()
    if installed then return end
    installed = true

    -- Hook ONLY public channels; Party / Raid / Guild / Officer / Instance / Whisper are untouched
    QB.SafeAPI.AddChatFilter("CHAT_MSG_CHANNEL", OnChatFilter)
    QB.SafeAPI.AddChatFilter("CHAT_MSG_YELL", OnChatFilter)
    QB.SafeAPI.AddChatFilter("CHAT_MSG_SAY", OnChatFilter)
end
