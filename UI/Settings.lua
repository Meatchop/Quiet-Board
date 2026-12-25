local _, QB = ...

local Settings = {}
QB.Settings = Settings

local frame = nil
local currentTab = "general"

---------------------------------------------------------------------------
-- Helper: Simple Labeled Checkbox & Stepper
---------------------------------------------------------------------------

local function CreateCheckbox(parent, label, getFn, setFn)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(22, 22)
    local fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(label)
    cb.label = fs
    cb:SetScript("OnShow", function(self) self:SetChecked(getFn() and true or false) end)
    cb:SetScript("OnClick", function(self) setFn(self:GetChecked() and true or false) end)
    return cb
end

local function CreateStepper(parent, label, minV, maxV, step, fmtFn, getFn, setFn)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(380, 24)

    local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lbl:SetPoint("LEFT", 0, 0)
    lbl:SetText(label)

    local valText = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    valText:SetPoint("RIGHT", -32, 0)
    valText:SetWidth(54)
    valText:SetJustifyH("CENTER")

    local minus = QB.Theme.CreateButton(row, 22, 20, "-", 12)
    minus:SetPoint("RIGHT", valText, "LEFT", -2, 0)

    local plus = QB.Theme.CreateButton(row, 22, 20, "+", 12)
    plus:SetPoint("LEFT", valText, "RIGHT", 2, 0)

    local function sync()
        local v = getFn()
        valText:SetText(fmtFn(v))
    end

    minus:SetScript("OnClick", function()
        local v = math.max(minV, math.floor(((getFn() - step) * 1000) + 0.5) / 1000)
        setFn(v)
        sync()
    end)
    plus:SetScript("OnClick", function()
        local v = math.min(maxV, math.floor(((getFn() + step) * 1000) + 0.5) / 1000)
        setFn(v)
        sync()
    end)

    row.Sync = sync
    row:SetScript("OnShow", sync)
    return row
end

---------------------------------------------------------------------------
-- Tab Panels: General, Watchlist, Muted & Learning
---------------------------------------------------------------------------

local function BuildGeneralTab(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    local y = -8
    local function place(widget, h)
        widget:SetPoint("TOPLEFT", 12, y)
        y = y - (h or 26)
    end

    place(CreateStepper(p, "Repeat Cooldown (per player)", 60, 1800, 60,
        function(v) return math.floor(v / 60) .. " min" end,
        function() return QB.db.dedupeCooldown end,
        function(v) QB.db.dedupeCooldown = v end))

    place(CreateStepper(p, "Semantic Similarity Threshold", 0.70, 0.96, 0.02,
        function(v) return string.format("%.0f%%", v * 100) end,
        function() return QB.db.semanticThreshold end,
        function(v) QB.db.semanticThreshold = v end))

    place(CreateStepper(p, "Listing Expiration (TTL)", 180, 1800, 60,
        function(v) return math.floor(v / 60) .. " min" end,
        function() return QB.db.listingTTL end,
        function(v) QB.db.listingTTL = v end))

    y = y - 6
    place(CreateCheckbox(p, "Meaningful-delta bypass (let urgent LF1M / last spot updates through)",
        function() return QB.db.deltaBypass end,
        function(v) QB.db.deltaBypass = v end), 24)

    place(CreateCheckbox(p, "Cross-alt syndicate dedupe (merge identical long ads across alts)",
        function() return QB.db.crossAltDedupe end,
        function(v) QB.db.crossAltDedupe = v end), 24)

    y = y - 6
    local exHdr = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    exHdr:SetPoint("TOPLEFT", 12, y)
    exHdr:SetText("|cFF66D9EFExemptions & Monitored Public Channels|r")
    y = y - 20

    place(CreateCheckbox(p, "Exempt Party & Raid members (never hide their messages)",
        function() return QB.db.exemptGroup end,
        function(v) QB.db.exemptGroup = v end), 22)

    place(CreateCheckbox(p, "Exempt Guild members",
        function() return QB.db.exemptGuild end,
        function(v) QB.db.exemptGuild = v end), 22)

    place(CreateCheckbox(p, "Exempt Friends",
        function() return QB.db.exemptFriends end,
        function(v) QB.db.exemptFriends = v end), 26)

    local chRow = CreateFrame("Frame", nil, p)
    chRow:SetSize(400, 24)
    chRow:SetPoint("TOPLEFT", 12, y)
    local c1 = CreateCheckbox(chRow, "Channels (Trade/LFG/World)", function() return QB.db.channels.CHANNEL end, function(v) QB.db.channels.CHANNEL = v end)
    c1:SetPoint("LEFT", 0, 0)
    local c2 = CreateCheckbox(chRow, "/Yell", function() return QB.db.channels.YELL end, function(v) QB.db.channels.YELL = v end)
    c2:SetPoint("LEFT", 195, 0)
    local c3 = CreateCheckbox(chRow, "/Say", function() return QB.db.channels.SAY end, function(v) QB.db.channels.SAY = v end)
    c3:SetPoint("LEFT", 265, 0)
    y = y - 30

    place(CreateCheckbox(p, "Show Minimap Button",
        function() return not (QB.db.minimap and QB.db.minimap.hide) end,
        function(v) QB.Alerts.SetMinimapVisible(v) end), 24)

    place(CreateCheckbox(p, "Play Sound on Watchlist Alert",
        function() return QB.db.watchlistSound end,
        function(v) QB.db.watchlistSound = v end), 24)

    return p
end

local function BuildWatchlistTab(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    local info = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", 12, -10)
    info:SetPoint("TOPRIGHT", -12, -10)
    info:SetJustifyH("LEFT")
    info:SetText("Pin rules to pop a quick alert toast when matching ads appear — even while /qb is closed.")

    local labelBox = QB.Theme.CreateEditBox(p, 115, 22, "Label (e.g. Hyjal)")
    labelBox:SetPoint("TOPLEFT", 12, -42)

    local textBox = QB.Theme.CreateEditBox(p, 140, 22, "Match words...")
    textBox:SetPoint("LEFT", labelBox, "RIGHT", 6, 0)

    local exBox = QB.Theme.CreateEditBox(p, 95, 22, "-exclude")
    exBox:SetPoint("LEFT", textBox, "RIGHT", 6, 0)

    local listArea = CreateFrame("Frame", nil, p, QB.SafeAPI.BackdropTemplate())
    listArea:SetPoint("TOPLEFT", 12, -74)
    listArea:SetPoint("BOTTOMRIGHT", -12, 12)
    QB.Theme.ApplyBackdrop(listArea, QB.Theme.COLORS.panel, QB.Theme.COLORS.border)

    local rows = {}
    local function refreshList()
        for i = 1, #rows do rows[i]:Hide() end
        local wl = (QB.db and QB.db.watchlist) or {}
        local y = -6
        for i = 1, #wl do
            local rule = wl[i]
            local r = rows[i]
            if not r then
                r = CreateFrame("Frame", nil, listArea)
                r:SetHeight(24)
                local cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
                cb:SetSize(20, 20)
                cb:SetPoint("LEFT", 4, 0)
                r.cb = cb

                local txt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
                txt:SetPoint("RIGHT", -56, 0)
                txt:SetJustifyH("LEFT")
                r.txt = txt

                local del = QB.Theme.CreateButton(r, 46, 18, "Delete", 9)
                del:SetPoint("RIGHT", -4, 0)
                r.del = del
                rows[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 4, y)
            r:SetPoint("TOPRIGHT", -4, y)
            r.cb:SetChecked(rule.enabled and true or false)
            r.cb:SetScript("OnClick", function(self)
                rule.enabled = self:GetChecked() and true or false
                if QB.Window and QB.Window.Refresh then QB.Window.Refresh() end
            end)
            local exStr = (rule.exclude and rule.exclude ~= "") and (" |cFFFF7777-" .. rule.exclude .. "|r") or ""
            r.txt:SetText(string.format("|cFF66D9EF%s|r  \"%s\"%s", rule.label or "Rule", rule.text or "*", exStr))
            r.del:SetScript("OnClick", function()
                table.remove(wl, i)
                refreshList()
                if QB.Window and QB.Window.Refresh then QB.Window.Refresh() end
            end)
            r:Show()
            y = y - 26
        end
    end

    local addBtn = QB.Theme.CreateButton(p, 52, 22, "Add", 10)
    addBtn:SetPoint("LEFT", exBox, "RIGHT", 6, 0)
    addBtn:SetScript("OnClick", function()
        local txt = (textBox:GetText() or ""):match("^%s*(.-)%s*$")
        if txt == "" then return end
        local lbl = (labelBox:GetText() or ""):match("^%s*(.-)%s*$")
        local ex = (exBox:GetText() or ""):match("^%s*(.-)%s*$")
        table.insert(QB.db.watchlist, {
            id = "rule_" .. tostring(QB.SafeAPI.Epoch()) .. "_" .. tostring(#QB.db.watchlist + 1),
            enabled = true,
            label = (lbl ~= "" and lbl) or txt,
            category = "all",
            text = txt,
            exclude = ex,
            sound = true,
        })
        labelBox:SetText(""); textBox:SetText(""); exBox:SetText("")
        labelBox.placeholder:Show(); textBox.placeholder:Show(); exBox.placeholder:Show()
        refreshList()
        if QB.Window and QB.Window.Refresh then QB.Window.Refresh() end
    end)

    p:SetScript("OnShow", refreshList)
    return p
end

local function BuildLearningTab(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    local modelInfo = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    modelInfo:SetPoint("TOPLEFT", 12, -12)
    modelInfo:SetPoint("TOPRIGHT", -12, -12)
    modelInfo:SetJustifyH("LEFT")
    modelInfo:SetSpacing(3)

    local resetBtn = QB.Theme.CreateButton(p, 165, 22, "Reset Learned Weights", 10)
    resetBtn:SetPoint("TOPLEFT", 12, -74)

    local capCB = CreateCheckbox(p, "Capture public samples to SavedVariables (for Tools/train_model.py)",
        function() return QB.db.captureSamples end,
        function(v) QB.db.captureSamples = v end)
    capCB:SetPoint("TOPLEFT", 12, -106)

    local muteHdr = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    muteHdr:SetPoint("TOPLEFT", 12, -140)
    muteHdr:SetText("|cFF66D9EFPermanently Muted Advertisers (Local)|r")

    local muteBox = CreateFrame("Frame", nil, p, QB.SafeAPI.BackdropTemplate())
    muteBox:SetPoint("TOPLEFT", 12, -158)
    muteBox:SetPoint("BOTTOMRIGHT", -12, 12)
    QB.Theme.ApplyBackdrop(muteBox, QB.Theme.COLORS.panel, QB.Theme.COLORS.border)

    local mRows = {}
    local function refresh()
        local learned = QB.Classifier.CountLearnedWeights()
        local samples = (QB.db and QB.db.capturedSamples) and #QB.db.capturedSamples or 0
        modelInfo:SetText(string.format(
            "|cFF66D9EFSemantic Model:|r %s (%d-dim vectors)\n|cFF66D9EFLocal Feedback Weights:|r %d adjustments learned from right-click corrections\n|cFF66D9EFCaptured Training Samples:|r %d stored",
            QB.SemanticModel.version or "1.0", QB.SemanticModel.dim or 24, learned, samples
        ))

        for i = 1, #mRows do mRows[i]:Hide() end
        local muted = (QB.db and QB.db.muted) or {}
        local keys = {}
        for k in pairs(muted) do table.insert(keys, k) end
        table.sort(keys)
        local y = -6
        for i = 1, math.min(8, #keys) do
            local k = keys[i]
            local info = muted[k]
            local r = mRows[i]
            if not r then
                r = CreateFrame("Frame", nil, muteBox)
                r:SetHeight(22)
                local txt = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                txt:SetPoint("LEFT", 6, 0)
                r.txt = txt
                local unm = QB.Theme.CreateButton(r, 56, 18, "Unmute", 9)
                unm:SetPoint("RIGHT", -6, 0)
                r.unm = unm
                mRows[i] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 4, y)
            r:SetPoint("TOPRIGHT", -4, y)
            r.txt:SetText((info and info.name) or k)
            r.unm:SetScript("OnClick", function()
                QB.Store.UnmuteSender(k)
                refresh()
            end)
            r:Show()
            y = y - 24
        end
    end

    resetBtn:SetScript("OnClick", function()
        QB.Classifier.ResetLearnedWeights()
        QB.SafeAPI.Print("Reset local learned semantic weights.")
        refresh()
    end)

    p:SetScript("OnShow", refresh)
    return p
end

---------------------------------------------------------------------------
-- Main Settings Window
---------------------------------------------------------------------------

function Settings.Build()
    if frame then return frame end
    local f = CreateFrame("Frame", "QuietBoardSettingsFrame", UIParent, QB.SafeAPI.BackdropTemplate())
    f:SetSize(460, 410)
    f:SetPoint("CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    QB.Theme.ApplyBackdrop(f, QB.Theme.COLORS.bg, QB.Theme.COLORS.accent)

    if _G.UISpecialFrames then
        table.insert(_G.UISpecialFrames, "QuietBoardSettingsFrame")
    end

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("|cFF66D9EFQuietBoard|r — Settings")

    local close = QB.Theme.CreateButton(f, 20, 20, "×", 12)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)

    local tabDefs = {
        { id = "general",   label = "General & Filters" },
        { id = "watchlist", label = "Watchlist Alerts" },
        { id = "learning",  label = "Semantic & Mute" },
    }
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", 4, -58)
    content:SetPoint("BOTTOMRIGHT", -4, 6)

    local panels = {
        general   = BuildGeneralTab(content),
        watchlist = BuildWatchlistTab(content),
        learning  = BuildLearningTab(content),
    }

    local tabBtns = {}
    local function selectTab(id)
        currentTab = id
        for tid, pan in pairs(panels) do
            pan:SetShown(tid == id)
        end
        for _, tb in ipairs(tabBtns) do
            tb.btn:SetActive(tb.id == id)
        end
    end

    local x = 10
    for _, td in ipairs(tabDefs) do
        local b = QB.Theme.CreateButton(f, 138, 22, td.label, 10)
        b:SetPoint("TOPLEFT", x, -32)
        b:SetScript("OnClick", function() selectTab(td.id) end)
        table.insert(tabBtns, { id = td.id, btn = b })
        x = x + 144
    end

    selectTab("general")
    f:Hide()
    frame = f
    return f
end

function Settings.Toggle()
    local f = Settings.Build()
    if f:IsShown() then f:Hide() else f:Show() end
end
