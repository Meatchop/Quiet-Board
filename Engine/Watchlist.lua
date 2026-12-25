local _, QB = ...

local Watchlist = {}
QB.Watchlist = Watchlist

local string_lower = string.lower
local string_gmatch = string.gmatch

-- Track last alert time per (ruleId .. ":" .. entryKey) to avoid spam alerts on reposts
local alertedAt = {}
local ALERT_THROTTLE = 300 -- 5 minutes per listing/rule pair

function Watchlist.ResetThrottle()
    alertedAt = {}
end

local function MatchesRule(rule, entry)
    if not rule or not rule.enabled then return false end
    local res = entry.result
    if not res then return false end

    -- Category filter ("all" matches any)
    if rule.category and rule.category ~= "" and rule.category ~= "all" then
        if not res.matched[rule.category] and entry.primary ~= rule.category then
            return false
        end
    end

    -- Optional intent filter
    if rule.intent and rule.intent ~= "" and rule.intent ~= "any" then
        if res.intent ~= rule.intent then return false end
    end

    -- Optional raid filter
    if rule.raid and rule.raid ~= "" then
        local hit = false
        for i = 1, #res.raids do
            if res.raids[i] == rule.raid then hit = true; break end
        end
        if not hit then return false end
    end

    local lower = res.analysis and res.analysis.lower or ""

    -- Negative exclusion keywords (comma or space separated)
    if rule.exclude and rule.exclude ~= "" then
        for ex in string_gmatch(string_lower(rule.exclude), "[^,%s]+") do
            if ex ~= "" and lower:find(ex, 1, true) then
                return false
            end
        end
    end

    -- Required text / semantic match
    if rule.text and rule.text ~= "" then
        local score = QB.Classifier.SemanticSearchScore(rule.text, entry)
        if score <= 0 then
            return false
        end
    end

    return true
end

function Watchlist.Check(entry, now)
    local db = QB.db
    if not db or not db.watchlist or #db.watchlist == 0 then return nil end

    for i = 1, #db.watchlist do
        local rule = db.watchlist[i]
        if MatchesRule(rule, entry) then
            local k = (rule.id or tostring(i)) .. ":" .. (entry.key or "")
            local last = alertedAt[k]
            if not last or (now - last) >= ALERT_THROTTLE then
                alertedAt[k] = now
                if QB.Alerts and QB.Alerts.ShowWatchToast then
                    QB.Alerts.ShowWatchToast(rule, entry)
                end
                return rule
            end
        end
    end
    return nil
end

function Watchlist.CountEnabled()
    local db = QB.db
    if not db or not db.watchlist then return 0 end
    local n = 0
    for i = 1, #db.watchlist do
        if db.watchlist[i].enabled then n = n + 1 end
    end
    return n
end
