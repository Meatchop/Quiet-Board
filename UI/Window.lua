local _, QB = ...

local Window = {}
QB.Window = Window

local mainFrame = nil
local ROW_HEIGHT = 44
local MAX_ROWS = 18

Window.filterState = {
    category = "all",
    sub = {},
    search = "",
    exclude = "",
}

local cachedResults = {}
local sidebarButtons = {}
local subChipButtons = {}
local rowFrames = {}
local needsRefresh = false
local lastAgeTick = 0

---------------------------------------------------------------------------
-- Helper: Build Compact Colored Inline Pill Summary for Each Row
---------------------------------------------------------------------------

local function BuildRowPills(entry, now)
    local res = entry.result
    local pills = {}

    if res then
        -- Raid badge
        if res.raids and #res.raids > 0 then
            local r = QB.Data.RAID_BY_ID[res.raids[1]]
            if r then
                table.insert(pills, "|cFFFF8C40[" .. r.short .. "]|r")
            end
            if QB.Store.IsEntryRaidSaved(entry) then
                table.insert(pills, "|cFFFF5555[Saved]|r")
            end
        elseif res.dungeons and #res.dungeons > 0 then
            local d = QB.Data.DUNGEON_BY_ID[res.dungeons[1]]
            if d then
                table.insert(pills, "|cFF66C8FF[" .. d.name .. "]|r")
            end
        elseif entry.guildTag then
            table.insert(pills, "|cFF55EE66<" .. entry.guildTag .. ">|r")
        end

        -- Intent / Paid Service badge
        if res.isPaidService then
            local tag = (res.intent == "SEEK") and "WTB Service" or "Paid Service"
            table.insert(pills, "|cFF44EE99[" .. tag .. "]|r")
        elseif res.intent == "OFFER" and entry.primary ~= "raids" and entry.primary ~= "dungeons" then
            table.insert(pills, "|cFF55DDAA[Offering]|r")
        elseif res.intent == "SEEK" and entry.primary ~= "raids" and entry.primary ~= "dungeons" then
            table.insert(pills, "|cFFFFCC55[Seeking]|r")
        end

        -- Roles needed (Raids / Dungeons / Services)
        if res.roles and (entry.primary == "raids" or entry.primary == "dungeons" or res.isPaidService) then
            local rParts = {}
            if res.roles.tank then table.insert(rParts, "Tank") end
            if res.roles.heal then table.insert(rParts, "Heal") end
            if #rParts > 0 then
                table.insert(pills, "|cFF88D4FF[" .. table.concat(rParts, "/") .. "]|r")
            end
        end

        -- Loot rules (SR, MS>OS, HR, GDKP)
        if res.analysis and res.analysis.lootRules then
            for i = 1, math.min(2, #res.analysis.lootRules) do
                local lr = res.analysis.lootRules[i]
                local col = (lr.key == "hr" or lr.key == "gdkp") and "|cFFFF6666" or "|cFFFFCC66"
                table.insert(pills, col .. "[" .. lr.label .. "]|r")
            end
        end

        -- Urgent slot badge
        if res.analysis and res.analysis.isUrgent and res.analysis.urgentLabel then
            table.insert(pills, "|cFFFF9933[" .. res.analysis.urgentLabel .. "]|r")
        end
    end

    -- Whispered memory badge
    local wAge = QB.Store.GetWhisperedAge(entry.senderKey, now)
    if wAge then
        table.insert(pills, "|cFFAA88FF[Whispered " .. QB.Theme.FormatAge(wAge) .. "]|r")
    end

    -- Multi-alt syndicate badge
    if entry.altCount and entry.altCount > 1 then
        table.insert(pills, "|cFFFF7777[" .. entry.altCount .. " alts]|r")
    end

    return table.concat(pills, " ")
end

---------------------------------------------------------------------------
-- Contextual Sub-Filter Chips Rebuild
---------------------------------------------------------------------------

local function RebuildSubChips()
    if not mainFrame or not mainFrame.chipBar then return end
    for i = 1, #subChipButtons do
        subChipButtons[i]:Hide()
    end

    local defs = QB.Data.SUBFILTERS[Window.filterState.category] or {}
    local x = 4
    for i = 1, #defs do
        local def = defs[i]
        local chip = subChipButtons[i]
        if not chip then
            chip = QB.Theme.CreateButton(mainFrame.chipBar, 80, 20, "", 10)
            subChipButtons[i] = chip
        end
        chip.label:SetText(def.label)
        local w = math.max(58, (chip.label:GetStringWidth() or 48) + 18)
        chip:SetSize(w, 20)
        chip:ClearAllPoints()
        chip:SetPoint("LEFT", mainFrame.chipBar, "LEFT", x, 0)
        chip:SetActive(Window.filterState.sub[def.id] == true)
        chip:SetScript("OnClick", function()
            local cur = Window.filterState.sub[def.id] == true
            Window.filterState.sub[def.id] = not cur or nil
            chip:SetActive(not cur)
            Window.Refresh()
        end)
        chip:Show()
        x = x + w + 4
    end

    if #defs == 0 then
        mainFrame.chipBar:SetHeight(4)
    else
        mainFrame.chipBar:SetHeight(26)
    end
end

---------------------------------------------------------------------------
-- Virtualized List Render (FauxScrollFrameTemplate)
---------------------------------------------------------------------------

local function UpdateVisibleRows()
    if not mainFrame or not mainFrame:IsShown() then return end
    local scroll = mainFrame.scrollFrame
    local total = #cachedResults
    local visibleCount = math.max(1, math.min(MAX_ROWS, math.floor((mainFrame.listContainer:GetHeight() - 4) / ROW_HEIGHT)))

    if FauxScrollFrame_Update then
        FauxScrollFrame_Update(scroll, total, visibleCount, ROW_HEIGHT)
    end
    local offset = (FauxScrollFrame_GetOffset and FauxScrollFrame_GetOffset(scroll)) or 0
    local now = QB.SafeAPI.Now()
    local dimAge = (QB.db and QB.db.listingDimAge) or 300

    for i = 1, MAX_ROWS do
        local row = rowFrames[i]
        local idx = offset + i
        if i <= visibleCount and idx <= total then
            local entry = cachedResults[idx]
            row.entry = entry
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", mainFrame.listContainer, "TOPLEFT", 2, -2 - (i - 1) * ROW_HEIGHT)
            row:SetPoint("TOPRIGHT", mainFrame.listContainer, "TOPRIGHT", -22, -2 - (i - 1) * ROW_HEIGHT)

            local isFav = QB.Store.IsFavorite(entry.senderKey)
            row.starBtn.label:SetText(isFav and "|cFFFFD700★|r" or "|cFF555B66☆|r")

            local hex = QB.SafeAPI.GetClassHex(entry.senderClass)
            local pills = BuildRowPills(entry, now)
            row.headerText:SetText(string.format("|cFF%s%s|r  |cFF77808C[%s]|r  %s",
                hex, entry.senderShort, entry.channelBase or "Chat", pills))

            local age = math.max(0, now - (entry.lastSeen or now))
            local repostStr = (entry.repostCount and entry.repostCount > 1) and (" |cFF66D9EF×" .. entry.repostCount .. "|r") or ""
            row.metaText:SetText(QB.Theme.FormatAge(age) .. repostStr)

            row.msgText:SetText(entry.rawText or "")

            local isDim = age >= dimAge
            row:SetAlpha(isDim and 0.62 or 1.0)

            local bg = entry.isUrgentHighlight and QB.Theme.COLORS.rowUrgent
                or ((idx % 2 == 0) and QB.Theme.COLORS.rowEven or QB.Theme.COLORS.rowOdd)
            row._baseBg = bg
            if row.SetBackdropColor then
                row:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
            end
            row:Show()
        else
            row.entry = nil
            row:Hide()
        end
    end

    mainFrame.emptyText:SetShown(total == 0)
end

---------------------------------------------------------------------------
-- Full Refresh (Sidebar counts + Query + Footer)
---------------------------------------------------------------------------

function Window.Refresh()
    if not mainFrame or not mainFrame:IsShown() then
        needsRefresh = true
        return
    end
    needsRefresh = false

    -- 1. Sidebar counts & policy states
    local counts = QB.Store.GetCategoryCounts()
    local policies = (QB.db and QB.db.policies) or QB.DEFAULTS.policies
    for i = 1, #QB.Data.CATEGORIES do
        local cat = QB.Data.CATEGORIES[i]
        local item = sidebarButtons[i]
        if item then
            local active = (Window.filterState.category == cat.id)
            item.btn:SetActive(active)
            local c = counts[cat.id] or 0
            item.countText:SetText(c > 0 and tostring(c) or "")
            if item.policyBtn and not cat.isVirtual then
                local pol = policies[cat.id] or "DEDUPE"
                local ps = QB.Theme.POLICY_STYLE[pol] or QB.Theme.POLICY_STYLE.DEDUPE
                item.policyBtn.label:SetText(ps.short)
                item.policyBtn.label:SetTextColor(ps.color[1], ps.color[2], ps.color[3])
                item.policyBtn._tooltip = cat.label .. "\n" .. ps.tip .. "\n(Click to cycle)"
            end
        end
    end

    -- 2. Pause button state
    local paused = QB.db and QB.db.paused
    mainFrame.pauseBtn:SetActive(paused)
    mainFrame.pauseBtn.label:SetText(paused and "|cFFFF8844Paused|r" or "Active")

    -- 3. Query & render rows
    cachedResults = QB.Store.Query(Window.filterState)
    UpdateVisibleRows()

    -- 4. Footer stats
    local watchCount = QB.Watchlist.CountEnabled()
    mainFrame.statsText:SetText(string.format(
        "Blocked |cFF66D9EF%d|r repeat ads  ·  |cFF55EE88%d|r active listings (%d shown)  ·  Watchlist: %d",
        QB.Store.blockedCount or 0, #QB.Store.entryList, #cachedResults, watchCount
    ))
end

---------------------------------------------------------------------------
-- Row Pool Factory
---------------------------------------------------------------------------

local function CreateRowFrame(parent, idx)
    local row = CreateFrame("Button", nil, parent, QB.SafeAPI.BackdropTemplate())
    row:SetHeight(ROW_HEIGHT - 2)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHyperlinksEnabled(true)
    QB.Theme.ApplyBackdrop(row, QB.Theme.COLORS.rowOdd, { 0.18, 0.20, 0.25, 0.8 })

    -- Star favorite button
    local star = CreateFrame("Button", nil, row)
    star:SetSize(20, 20)
    star:SetPoint("TOPLEFT", 4, -3)
    local sfs = star:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sfs:SetPoint("CENTER")
    star.label = sfs
    star:SetScript("OnClick", function()
        if row.entry then
            QB.Store.ToggleFavorite(row.entry.senderKey, row.entry.senderShort)
        end
    end)
    row.starBtn = star

    -- Whisper button on right
    local wBtn = QB.Theme.CreateButton(row, 58, 22, "Whisper", 10)
    wBtn:SetPoint("RIGHT", -6, 0)
    wBtn:SetScript("OnClick", function()
        if row.entry then
            QB.SafeAPI.OpenWhisper(row.entry.sender)
            QB.Store.MarkWhispered(row.entry.sender)
        end
    end)
    row.whisperBtn = wBtn

    -- Age + repost count
    local meta = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    meta:SetPoint("TOPRIGHT", wBtn, "TOPLEFT", -8, 8)
    meta:SetJustifyH("RIGHT")
    row.metaText = meta

    -- Header line: Sender + Channel + Pills
    local hdr = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hdr:SetPoint("TOPLEFT", star, "TOPRIGHT", 2, -2)
    hdr:SetPoint("RIGHT", meta, "LEFT", -6, 0)
    hdr:SetJustifyH("LEFT")
    hdr:SetWordWrap(false)
    row.headerText = hdr

    -- Message line (with native clickable WoW hyperlinks)
    local msg = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    msg:SetPoint("TOPLEFT", row, "TOPLEFT", 26, -21)
    msg:SetPoint("RIGHT", wBtn, "LEFT", -8, 0)
    msg:SetJustifyH("LEFT")
    msg:SetWordWrap(false)
    msg:SetTextColor(0.86, 0.88, 0.91)
    row.msgText = msg

    -- Hover + Tooltip for full wrapped message
    row:SetScript("OnEnter", function(self)
        local c = QB.Theme.COLORS.rowHover
        if self.SetBackdropColor then self:SetBackdropColor(c[1], c[2], c[3], c[4]) end
        if self.entry then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            local hex = QB.SafeAPI.GetClassHex(self.entry.senderClass)
            GameTooltip:AddLine("|cFF" .. hex .. self.entry.sender .. "|r  |cFF8892A0(" .. (self.entry.channelBase or "Chat") .. ")|r")
            GameTooltip:AddLine(self.entry.rawText or "", 0.95, 0.95, 0.95, true)
            local catMeta = QB.Data.CATEGORY_BY_ID[self.entry.primary]
            GameTooltip:AddLine(string.format("Category: %s (%.0f%%)  ·  Right-click for options / teach filter",
                catMeta and catMeta.label or self.entry.primary, (self.entry.confidence or 0) * 100), 0.45, 0.80, 0.90)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        local bg = self._baseBg or QB.Theme.COLORS.rowOdd
        if self.SetBackdropColor then self:SetBackdropColor(bg[1], bg[2], bg[3], bg[4]) end
        GameTooltip:Hide()
    end)

    -- Native clickable [Item] / [Enchant] / [Spell] hyperlink support
    row:SetScript("OnHyperlinkEnter", function(self, link)
        if not link then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    row:SetScript("OnHyperlinkLeave", function()
        GameTooltip:Hide()
    end)
    row:SetScript("OnHyperlinkClick", function(self, link, text, button)
        if IsShiftKeyDown() and HandleModifiedItemClick then
            pcall(HandleModifiedItemClick, text or link)
        elseif SetItemRef then
            pcall(SetItemRef, link, text, button, self)
        end
    end)

    row:SetScript("OnClick", function(self, button)
        if not self.entry then return end
        if button == "RightButton" then
            QB.ContextMenu.ShowForEntry(self.entry, self)
        else
            QB.ContextMenu.Hide()
            if IsShiftKeyDown() then
                QB.ContextMenu.ShowWhyMatched(self.entry)
            end
        end
    end)

    row:Hide()
    return row
end

---------------------------------------------------------------------------
-- Build Main Window
---------------------------------------------------------------------------

function Window.Build()
    if mainFrame then return mainFrame end
    local dbWin = (QB.db and QB.db.window) or QB.DEFAULTS.window

    local f = CreateFrame("Frame", "QuietBoardMainFrame", UIParent, QB.SafeAPI.BackdropTemplate())
    f:SetSize(dbWin.width or 820, dbWin.height or 520)
    f:SetPoint(dbWin.point or "CENTER", UIParent, dbWin.point or "CENTER", dbWin.x or 0, dbWin.y or 40)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(660, 380, 1200, 820)
    elseif f.SetMinResize then
        f:SetMinResize(660, 380)
        f:SetMaxResize(1200, 820)
    end
    QB.Theme.ApplyBackdrop(f, QB.Theme.COLORS.bg, QB.Theme.COLORS.border)

    -- Allow Escape to close
    if _G.UISpecialFrames then
        table.insert(_G.UISpecialFrames, "QuietBoardMainFrame")
    end

    -- Header bar (draggable)
    local header = CreateFrame("Frame", nil, f, QB.SafeAPI.BackdropTemplate())
    header:SetHeight(36)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    QB.Theme.ApplyBackdrop(header, { 0.06, 0.07, 0.09, 0.98 }, QB.Theme.COLORS.border)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() f:StartMoving() end)
    header:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        if QB.db and QB.db.window then
            local pt, _, _, x, y = f:GetPoint()
            QB.db.window.point, QB.db.window.x, QB.db.window.y = pt, math.floor(x), math.floor(y)
        end
    end)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", 12, 0)
    title:SetText("|cFF66D9EFQuietBoard|r  |cFF6A7382v" .. QB.VERSION .. "|r")

    -- Close button
    local closeBtn = QB.Theme.CreateButton(header, 22, 22, "×", 13)
    closeBtn:SetPoint("RIGHT", -7, 0)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- Settings button
    local cfgBtn = QB.Theme.CreateButton(header, 62, 22, "Settings", 10)
    cfgBtn:SetPoint("RIGHT", closeBtn, "LEFT", -5, 0)
    cfgBtn:SetScript("OnClick", function()
        if QB.Settings and QB.Settings.Toggle then QB.Settings.Toggle() end
    end)

    -- Pause / Active button
    local pauseBtn = QB.Theme.CreateButton(header, 56, 22, "Active", 10)
    pauseBtn:SetPoint("RIGHT", cfgBtn, "LEFT", -5, 0)
    pauseBtn._tooltip = "Toggle public chat suppression on/off (listings keep indexing either way)"
    pauseBtn:SetScript("OnClick", function()
        if QB.db then
            QB.db.paused = not QB.db.paused
            Window.Refresh()
        end
    end)
    f.pauseBtn = pauseBtn

    -- Exclude input box
    local exBox = QB.Theme.CreateEditBox(header, 115, 22, "-exclude...")
    exBox:SetPoint("RIGHT", pauseBtn, "LEFT", -8, 0)
    exBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        self.placeholder:SetShown(txt == "")
        Window.filterState.exclude = txt
        Window.Refresh()
    end)
    f.excludeBox = exBox

    -- Semantic / Text Search box
    local searchBox = QB.Theme.CreateEditBox(header, 195, 22, "Search (text or meaning)...")
    searchBox:SetPoint("RIGHT", exBox, "LEFT", -6, 0)
    searchBox:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        self.placeholder:SetShown(txt == "")
        Window.filterState.search = txt
        Window.Refresh()
    end)
    f.searchBox = searchBox

    -- Left Sidebar (Categories + Inline Policy Toggle)
    local sidebar = CreateFrame("Frame", nil, f, QB.SafeAPI.BackdropTemplate())
    sidebar:SetWidth(182)
    sidebar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 1)
    sidebar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 28)
    QB.Theme.ApplyBackdrop(sidebar, QB.Theme.COLORS.sidebar, QB.Theme.COLORS.border)

    local sideHdr = sidebar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sideHdr:SetPoint("TOPLEFT", 10, -8)
    sideHdr:SetText("CATEGORIES          CHAT")

    local y = -24
    for i = 1, #QB.Data.CATEGORIES do
        local cat = QB.Data.CATEGORIES[i]
        local rowBtn = QB.Theme.CreateButton(sidebar, 136, 24, "", 11)
        rowBtn:SetPoint("TOPLEFT", 6, y)
        rowBtn.label:ClearAllPoints()
        rowBtn.label:SetPoint("LEFT", 8, 0)
        rowBtn.label:SetText(cat.label)
        rowBtn.label:SetTextColor(cat.color[1], cat.color[2], cat.color[3])

        local cnt = rowBtn:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        cnt:SetPoint("RIGHT", -6, 0)
        cnt:SetText("")

        rowBtn:SetScript("OnClick", function()
            Window.filterState.category = cat.id
            Window.filterState.sub = {}
            RebuildSubChips()
            Window.Refresh()
        end)

        local polBtn = nil
        if not cat.isVirtual then
            polBtn = QB.Theme.CreateButton(sidebar, 30, 24, "1x", 10)
            polBtn:SetPoint("LEFT", rowBtn, "RIGHT", 3, 0)
            polBtn:SetScript("OnClick", function()
                if not QB.db then return end
                local cur = QB.db.policies[cat.id] or "DEDUPE"
                QB.db.policies[cat.id] = QB.Theme.NextPolicy(cur)
                Window.Refresh()
            end)
        else
            rowBtn:SetWidth(169)
        end

        sidebarButtons[i] = { btn = rowBtn, countText = cnt, policyBtn = polBtn }
        y = y - 27
    end

    -- Contextual Sub-Filter Chip Bar
    local chipBar = CreateFrame("Frame", nil, f)
    chipBar:SetHeight(26)
    chipBar:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 6, -4)
    chipBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -6, -4)
    f.chipBar = chipBar

    -- Main Listing Container + FauxScrollFrame
    local listBox = CreateFrame("Frame", nil, f, QB.SafeAPI.BackdropTemplate())
    listBox:SetPoint("TOPLEFT", chipBar, "BOTTOMLEFT", 0, -4)
    listBox:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 30)
    QB.Theme.ApplyBackdrop(listBox, QB.Theme.COLORS.panel, QB.Theme.COLORS.border)
    f.listContainer = listBox

    local scroll = CreateFrame("ScrollFrame", "QuietBoardScrollFrame", listBox, "FauxScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -2)
    scroll:SetPoint("BOTTOMRIGHT", -24, 2)
    scroll:SetScript("OnVerticalScroll", function(self, offset)
        if FauxScrollFrame_OnVerticalScroll then
            FauxScrollFrame_OnVerticalScroll(self, offset, ROW_HEIGHT, UpdateVisibleRows)
        end
    end)
    f.scrollFrame = scroll

    for i = 1, MAX_ROWS do
        rowFrames[i] = CreateRowFrame(listBox, i)
    end

    local emptyText = listBox:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER")
    emptyText:SetText("No matching listings yet.\nPublic ads will appear here automatically — or run |cFF66D9EF/qb test|r to simulate Forever chat!")
    f.emptyText = emptyText

    -- Footer Bar
    local footer = CreateFrame("Frame", nil, f, QB.SafeAPI.BackdropTemplate())
    footer:SetHeight(28)
    footer:SetPoint("BOTTOMLEFT", 1, 1)
    footer:SetPoint("BOTTOMRIGHT", -1, 1)
    QB.Theme.ApplyBackdrop(footer, { 0.06, 0.07, 0.09, 0.98 }, QB.Theme.COLORS.border)

    local statsText = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statsText:SetPoint("LEFT", 10, 0)
    statsText:SetTextColor(0.75, 0.78, 0.84)
    f.statsText = statsText

    -- Resize Grip
    local grip = CreateFrame("Button", nil, footer)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    local gfs = grip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    gfs:SetPoint("CENTER")
    gfs:SetText("◢")
    grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        if QB.db and QB.db.window then
            QB.db.window.width = math.floor(f:GetWidth())
            QB.db.window.height = math.floor(f:GetHeight())
        end
        UpdateVisibleRows()
    end)

    local testBtn = QB.Theme.CreateButton(footer, 56, 20, "Test", 10)
    testBtn:SetPoint("RIGHT", grip, "LEFT", -6, 0)
    testBtn._tooltip = "Inject realistic WoW Forever test messages (/qb test)"
    testBtn:SetScript("OnClick", function()
        if QB.DryRun and QB.DryRun.Run then QB.DryRun.Run() end
    end)

    local clearBtn = QB.Theme.CreateButton(footer, 54, 20, "Clear", 10)
    clearBtn:SetPoint("RIGHT", testBtn, "LEFT", -5, 0)
    clearBtn._tooltip = "Clear current listings from the board"
    clearBtn:SetScript("OnClick", function() QB.Store.ClearAll() end)

    f:SetScript("OnSizeChanged", function()
        UpdateVisibleRows()
    end)

    -- 1-second lightweight age ticker only while window is shown
    f:SetScript("OnUpdate", function(_, elapsed)
        lastAgeTick = lastAgeTick + elapsed
        if lastAgeTick >= 1.0 then
            lastAgeTick = 0
            if needsRefresh then
                Window.Refresh()
            else
                UpdateVisibleRows()
            end
        end
    end)

    f:SetScript("OnShow", function()
        RebuildSubChips()
        Window.Refresh()
    end)

    f:SetScript("OnHide", function()
        QB.ContextMenu.Hide()
    end)

    f:Hide()
    mainFrame = f

    -- Subscribe to store updates
    QB.Store.Subscribe(function()
        if mainFrame and mainFrame:IsShown() then
            Window.Refresh()
        else
            needsRefresh = true
        end
        if QB.Alerts and QB.Alerts.UpdateMinimapBadge then
            QB.Alerts.UpdateMinimapBadge()
        end
    end)

    return f
end

function Window.Toggle()
    local f = Window.Build()
    if f:IsShown() then f:Hide() else f:Show() end
end

function Window.Show()
    local f = Window.Build()
    f:Show()
end
