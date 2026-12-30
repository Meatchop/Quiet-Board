local _, QB = ...

local SettingsUI = {}
QB.Settings = SettingsUI

local registeredPanel = nil
local categoryID = nil

---------------------------------------------------------------------------
-- Native Blizzard Control Factories (UICheckButtonTemplate / WowStyle1DropdownTemplate)
---------------------------------------------------------------------------

local function AddSectionHeader(parent, anchor, text, yGap)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, yGap or -16)
    fs:SetText(text)
    return fs
end

local function AddCheckbox(parent, anchor, label, tooltip, getFn, setFn, xOff, yGap)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff or 0, yGap or -4)
    if cb.Text then
        cb.Text:SetFontObject("GameFontHighlightSmall")
        cb.Text:SetText(label)
        cb:SetHitRectInsets(0, -(cb.Text:GetStringWidth() or 120) - 4, 0, 0)
    end
    cb:SetScript("OnShow", function(self) self:SetChecked(getFn() and true or false) end)
    cb:SetScript("OnClick", function(self)
        setFn(self:GetChecked() and true or false)
        QB.SafeAPI.PlaySound(self:GetChecked() and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF", 856)
    end)
    if tooltip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(label, 1, 0.82, 0)
            GameTooltip:AddLine(tooltip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return cb
end

local function AddDropdownRow(parent, anchor, label, options, getFn, setFn, width)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(460, 26)
    row:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -6)

    local lbl = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", 4, 0)
    lbl:SetText(label)

    local dd = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    dd:SetPoint("RIGHT", 0, 0)
    dd:SetWidth(width or 195)
    dd:SetupMenu(function(_, root)
        for i = 1, #options do
            local opt = options[i]
            root:CreateRadio(opt.label,
                function() return getFn() == opt.id end,
                function() setFn(opt.id) end)
        end
    end)
    row.dropdown = dd
    return row
end

---------------------------------------------------------------------------
-- Build Native Game Menu -> Options -> AddOns -> QuietBoard Canvas
---------------------------------------------------------------------------

function SettingsUI.Init()
    if registeredPanel then return registeredPanel end

    local panel = CreateFrame("Frame", "QuietBoardOptionsPanel")
    panel.name = "QuietBoard"

    local scroll = CreateFrame("ScrollFrame", "QuietBoardOptionsScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -26, 4)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(560, 1020)
    scroll:SetScrollChild(content)

    local title = content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("QuietBoard")

    local sub = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    sub:SetText("Public chat deduplication and Bulletin Board preferences. Party, Raid, Guild, and Whisper chat are never filtered.")
    sub:SetWidth(530)
    sub:SetJustifyH("LEFT")

    -- Section 1: Public Chat Filtering
    local last = AddSectionHeader(content, sub, "Public Chat Filtering", -16)

    last = AddCheckbox(content, last, "Pause public chat filtering",
        "Temporarily stop hiding repeated public ads while continuing to index the Bulletin Board.",
        function() return QB.db.paused end,
        function(v) QB.db.paused = v end)

    last = AddCheckbox(content, last, "Allow urgent final-spot updates (LF1M / last spot)",
        "Let a raid or dungeon group's final-fill update appear in chat once even within the cooldown window.",
        function() return QB.db.deltaBypass end,
        function(v) QB.db.deltaBypass = v end)

    last = AddCheckbox(content, last, "Merge identical long ads across alts",
        "Group identical long advertisements posted by multiple alt accounts into a single listing.",
        function() return QB.db.crossAltDedupe end,
        function(v) QB.db.crossAltDedupe = v end)

    last = AddDropdownRow(content, last, "Repeat Cooldown (per player)", {
        { id = 120,  label = "2 minutes" },
        { id = 300,  label = "5 minutes" },
        { id = 600,  label = "10 minutes (Default)" },
        { id = 900,  label = "15 minutes" },
        { id = 1800, label = "30 minutes" },
    }, function() return QB.db.dedupeCooldown end, function(v) QB.db.dedupeCooldown = v end)

    last = AddDropdownRow(content, last, "Listing Expiration (TTL)", {
        { id = 300,  label = "5 minutes" },
        { id = 600,  label = "10 minutes" },
        { id = 720,  label = "12 minutes (Default)" },
        { id = 1200, label = "20 minutes" },
        { id = 1800, label = "30 minutes" },
    }, function() return QB.db.listingTTL end, function(v) QB.db.listingTTL = v end)

    last = AddDropdownRow(content, last, "Reworded-Ad Sensitivity", {
        { id = 0.92, label = "Strict (92%)" },
        { id = 0.86, label = "Balanced (86%)" },
        { id = 0.78, label = "Aggressive (78%)" },
    }, function() return QB.db.semanticThreshold end, function(v) QB.db.semanticThreshold = v end)

    -- Section 2: Channels & Exemptions
    last = AddSectionHeader(content, last, "Monitored Channels & Exemptions", -16)

    last = AddCheckbox(content, last, "Public Channels (Trade, LFG, World, General)", nil,
        function() return QB.db.channels.CHANNEL end, function(v) QB.db.channels.CHANNEL = v end)
    last = AddCheckbox(content, last, "/Yell", nil,
        function() return QB.db.channels.YELL end, function(v) QB.db.channels.YELL = v end)
    last = AddCheckbox(content, last, "/Say", nil,
        function() return QB.db.channels.SAY end, function(v) QB.db.channels.SAY = v end)

    last = AddCheckbox(content, last, "Exempt Party & Raid members", nil,
        function() return QB.db.exemptGroup end, function(v) QB.db.exemptGroup = v end, 0, -8)
    last = AddCheckbox(content, last, "Exempt Guild members in public channels (Guild chat is never filtered)", nil,
        function() return QB.db.exemptGuild end, function(v) QB.db.exemptGuild = v end)
    last = AddCheckbox(content, last, "Exempt Friends", nil,
        function() return QB.db.exemptFriends end, function(v) QB.db.exemptFriends = v end)

    -- Section 3: Per-Tab Chat Behavior (exact 1-to-1 match with Filters tab)
    last = AddSectionHeader(content, last, "Per-Tab Chat Behavior", -16)
    local policyDropdowns = {}
    for _, grp in ipairs(QB.Data.FILTER_GROUPS) do
        local gid = grp.id
        local opts = grp.allowSilence and QB.Data.POLICY_OPTIONS or QB.Data.POLICY_OPTIONS_NO_SILENCE
        last = AddDropdownRow(content, last, grp.label, opts,
            function()
                local v = (QB.db.policies and QB.db.policies[gid]) or "DEDUPE"
                if not grp.allowSilence and v == "BOARD_ONLY" then v = "DEDUPE" end
                return v
            end,
            function(v)
                QB.db.policies[gid] = v
                if QB.Window and QB.Window.Refresh then QB.Window.Refresh() end
            end, 195)
        table.insert(policyDropdowns, last.dropdown)
    end

    -- Section 4: Watchlist Alerts
    last = AddSectionHeader(content, last, "Watchlist Alerts", -16)

    last = AddCheckbox(content, last, "Play sound on Watchlist alert", nil,
        function() return QB.db.watchlistSound end, function(v) QB.db.watchlistSound = v end)

    local wlInputRow = CreateFrame("Frame", nil, content)
    wlInputRow:SetSize(520, 26)
    wlInputRow:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -6)

    local wlLabel = CreateFrame("EditBox", nil, wlInputRow, "InputBoxTemplate")
    wlLabel:SetSize(120, 22)
    wlLabel:SetPoint("LEFT", 0, 0)
    wlLabel:SetAutoFocus(false)

    local wlText = CreateFrame("EditBox", nil, wlInputRow, "InputBoxTemplate")
    wlText:SetSize(165, 22)
    wlText:SetPoint("LEFT", wlLabel, "RIGHT", 12, 0)
    wlText:SetAutoFocus(false)

    local wlEx = CreateFrame("EditBox", nil, wlInputRow, "InputBoxTemplate")
    wlEx:SetSize(105, 22)
    wlEx:SetPoint("LEFT", wlText, "RIGHT", 12, 0)
    wlEx:SetAutoFocus(false)

    local wlHint = content:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    wlHint:SetPoint("TOPLEFT", wlInputRow, "BOTTOMLEFT", 0, -2)
    wlHint:SetText("Fields: Label  |  Match words (e.g. crusader)  |  Exclude words (optional)")

    local wlList = CreateFrame("Frame", nil, content)
    wlList:SetSize(520, 96)
    wlList:SetPoint("TOPLEFT", wlHint, "BOTTOMLEFT", 0, -6)

    local wlRows = {}
    local function RefreshWatchlist()
        for i = 1, #wlRows do wlRows[i]:Hide() end
        local wl = (QB.db and QB.db.watchlist) or {}
        local y = 0
        for i = 1, math.min(4, #wl) do
            local rule = wl[i]
            local r = wlRows[i]
            if not r then
                r = CreateFrame("Frame", nil, wlList)
                r:SetSize(500, 22)
                local cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
                cb:SetSize(20, 20)
                cb:SetPoint("LEFT", 0, 0)
                r.cb = cb
                local txt = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
                txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
                txt:SetPoint("RIGHT", -64, 0)
                txt:SetJustifyH("LEFT")
                r.txt = txt
                local del = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
                del:SetSize(58, 20)
                del:SetPoint("RIGHT", 0, 0)
                del:SetText("Delete")
                r.del = del
                wlRows[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, y)
            r.cb:SetChecked(rule.enabled and true or false)
            r.cb:SetScript("OnClick", function(self) rule.enabled = self:GetChecked() and true or false end)
            local exStr = (rule.exclude and rule.exclude ~= "") and (" -" .. rule.exclude) or ""
            r.txt:SetText(string.format("%s: \"%s\"%s", rule.label or "Rule", rule.text or "*", exStr))
            r.del:SetScript("OnClick", function()
                table.remove(wl, i)
                RefreshWatchlist()
            end)
            r:Show()
            y = y - 24
        end
    end

    local wlAdd = CreateFrame("Button", nil, wlInputRow, "UIPanelButtonTemplate")
    wlAdd:SetSize(64, 22)
    wlAdd:SetPoint("LEFT", wlEx, "RIGHT", 10, 0)
    wlAdd:SetText("Add")
    wlAdd:SetScript("OnClick", function()
        local txt = (wlText:GetText() or ""):match("^%s*(.-)%s*$")
        if txt == "" then return end
        local lbl = (wlLabel:GetText() or ""):match("^%s*(.-)%s*$")
        local ex = (wlEx:GetText() or ""):match("^%s*(.-)%s*$")
        table.insert(QB.db.watchlist, {
            id = "rule_" .. tostring(QB.SafeAPI.Epoch()) .. "_" .. tostring(#QB.db.watchlist + 1),
            enabled = true,
            label = (lbl ~= "" and lbl) or txt,
            category = "all",
            text = txt,
            exclude = ex,
            sound = true,
        })
        wlLabel:SetText(""); wlText:SetText(""); wlEx:SetText("")
        RefreshWatchlist()
    end)

    -- Section 5: Interface, Mute List & Learning
    last = AddSectionHeader(content, wlList, "Interface, Local Mute & Learning", -12)

    last = AddCheckbox(content, last, "Show Minimap Button (Addon Compartment is always enabled)", nil,
        function() return not (QB.db.minimap and QB.db.minimap.hide) end,
        function(v) QB.Alerts.SetMinimapVisible(v) end)

    last = AddCheckbox(content, last, "Capture public chat samples for offline trainer (Tools/train_model.py)", nil,
        function() return QB.db.captureSamples end,
        function(v) QB.db.captureSamples = v end)

    local learnText = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    learnText:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 4, -8)

    local resetLearnBtn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    resetLearnBtn:SetSize(185, 22)
    resetLearnBtn:SetPoint("TOPLEFT", learnText, "BOTTOMLEFT", 0, -6)
    resetLearnBtn:SetText("Reset Learned Adjustments")

    local clearMuteBtn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    clearMuteBtn:SetSize(165, 22)
    clearMuteBtn:SetPoint("LEFT", resetLearnBtn, "RIGHT", 8, 0)
    clearMuteBtn:SetText("Clear Muted List")

    local function RefreshLearningInfo()
        local learned = QB.Classifier.CountLearnedWeights()
        local mutedCount = 0
        if QB.db and QB.db.muted then
            for _ in pairs(QB.db.muted) do mutedCount = mutedCount + 1 end
        end
        learnText:SetText(string.format("Learned adjustments: %d   ·   Permanently muted advertisers: %d", learned, mutedCount))
    end

    resetLearnBtn:SetScript("OnClick", function()
        QB.Classifier.ResetLearnedWeights()
        RefreshLearningInfo()
    end)
    clearMuteBtn:SetScript("OnClick", function()
        if QB.db then QB.db.muted = {} end
        QB.Store.mutedSession = {}
        RefreshLearningInfo()
    end)

    panel:SetScript("OnShow", function()
        for i = 1, #policyDropdowns do
            local dd = policyDropdowns[i]
            if dd and dd.GenerateMenu then
                pcall(dd.GenerateMenu, dd)
            end
        end
        RefreshWatchlist()
        RefreshLearningInfo()
    end)

    if _G.Settings and type(_G.Settings.RegisterCanvasLayoutCategory) == "function" then
        local cat = _G.Settings.RegisterCanvasLayoutCategory(panel, panel.name, panel.name)
        _G.Settings.RegisterAddOnCategory(cat)
        categoryID = cat:GetID()
    elseif type(_G.InterfaceOptions_AddCategory) == "function" then
        _G.InterfaceOptions_AddCategory(panel)
    end

    registeredPanel = panel
    return panel
end

function SettingsUI.Open()
    SettingsUI.Init()
    if categoryID and _G.Settings and type(_G.Settings.OpenToCategory) == "function" then
        pcall(_G.Settings.OpenToCategory, categoryID)
    elseif registeredPanel and type(_G.InterfaceOptionsFrame_OpenToCategory) == "function" then
        pcall(_G.InterfaceOptionsFrame_OpenToCategory, registeredPanel)
    end
end

SettingsUI.Toggle = SettingsUI.Open
