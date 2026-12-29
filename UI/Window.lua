local _, QB = ...

local Window = {}
QB.Window = Window

local mainFrame = nil
local detailsDialog = nil
local scrollBox = nil
local scrollBar = nil
local dungeonDropdown = nil
local filterDropdown = nil
local searchBox = nil
local detailHeader = nil
local detailBody = nil
local countText = nil
local whisperBtn = nil
local inviteBtn = nil
local emptyText = nil
local browseWidgets = {}
local filtersPanel = nil
local filterPolicyRows = {}
local filterStatsText = nil
local bottomTabs = {}

local cachedEntries = {}
local selectedKey = nil
local needsRefresh = false
local lastAgeTick = 0

local function DefaultFilterState(tabId)
    return {
        tab       = tabId or "all",
        subCat    = "all",
        raidId    = "all",
        dungeonId = "all",
        intent    = "all",
        svcRole   = "all",
        summonSub = "all",
        guildVibe = "all",
        nearLevel = false,
        needTank  = false,
        needHeal  = false,
        hideHR    = false,
        hideSaved = false,
        hidePaid  = false,
        favOnly   = false,
        search    = "",
        sortKey   = "age",
        sortAsc   = true,
    }
end

Window.filterState = DefaultFilterState("all")

local function IsDefaultFilter()
    local fs = Window.filterState
    return fs.subCat == "all"
        and fs.raidId == "all"
        and fs.dungeonId == "all"
        and fs.intent == "all"
        and fs.svcRole == "all"
        and fs.summonSub == "all"
        and fs.guildVibe == "all"
        and not fs.nearLevel
        and not fs.needTank
        and not fs.needHeal
        and not fs.hideHR
        and not fs.hideSaved
        and not fs.hidePaid
        and not fs.favOnly
end

local function UpdateDungeonDropdownText()
    if not dungeonDropdown then return end
    local did = Window.filterState.dungeonId or "all"
    local label = "All Dungeons"
    if did ~= "all" and QB.Data.DUNGEON_BY_ID and QB.Data.DUNGEON_BY_ID[did] then
        label = QB.Data.DUNGEON_BY_ID[did].name
    end
    if dungeonDropdown.OverrideText then
        dungeonDropdown:OverrideText(label)
    elseif dungeonDropdown.SetDefaultText then
        dungeonDropdown:SetDefaultText(label)
    end
end

local function ResetTabFilters()
    local curTab = Window.filterState.tab
    local curSearch = Window.filterState.search
    local curSort = Window.filterState.sortKey
    local curAsc = Window.filterState.sortAsc
    Window.filterState = DefaultFilterState(curTab)
    Window.filterState.search = curSearch
    Window.filterState.sortKey = curSort
    Window.filterState.sortAsc = curAsc
    UpdateDungeonDropdownText()
end

local function GetSelectedEntry()
    if not selectedKey then return nil end
    for i = 1, #cachedEntries do
        if cachedEntries[i].key == selectedKey then
            return cachedEntries[i]
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Compact Native Listing Details Dialog (Only opened via Right-Click)
---------------------------------------------------------------------------

local function ShowListingDetails(entry)
    if not entry or not entry.result then return end
    if not detailsDialog then
        local d = CreateFrame("Frame", "QuietBoardDetailsDialog", UIParent, "BasicFrameTemplateWithInset")
        d:SetSize(360, 215)
        d:SetPoint("CENTER")
        d:SetFrameStrata("DIALOG")
        d:SetMovable(true)
        d:EnableMouse(true)
        d:SetClampedToScreen(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        if d.TitleText then d.TitleText:SetText("Listing Details") end
        if _G.UISpecialFrames then
            table.insert(_G.UISpecialFrames, "QuietBoardDetailsDialog")
        end

        local body = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        body:SetPoint("TOPLEFT", 16, -34)
        body:SetPoint("BOTTOMRIGHT", -16, 14)
        body:SetJustifyH("LEFT")
        body:SetJustifyV("TOP")
        body:SetSpacing(3)
        d.body = body
        detailsDialog = d
    end

    local res = entry.result
    local catMeta = QB.Data.CATEGORY_BY_ID[entry.primary]
    local catName = catMeta and catMeta.label or entry.primary
    local locLabel = QB.Store.FormatLocationLabel(entry) or "Unknown"
    local lines = {
        string.format("|cFFFFD100Category:|r %s (%.0f%%)   |cFFFFD100Intent:|r %s   |cFFFFD100Ad:|r %.0f%%",
            catName, (entry.confidence or 0) * 100, res.intent or "GENERAL", (res.adScore or 0) * 100),
        string.format("|cFFFFD100Player:|r %s (%s)   |cFFFFD100Location:|r %s",
            entry.senderShort, entry.senderClass or "Unknown", locLabel),
        string.format("|cFFFFD100Channel:|r %s   |cFFFFD100Seen:|r ×%d (%s, sim %.2f)",
            entry.channelBase or "Channel", entry.repostCount or 1, entry.lastDedupeReason or "unique", entry.lastDedupeSim or 0),
        "",
        "|cFFFFD100Matched Signals:|r",
    }
    if res.reasons and #res.reasons > 0 then
        for i = 1, #res.reasons do
            local r = res.reasons[i]
            local sign = r.weight >= 0 and "+" or ""
            table.insert(lines, string.format("  %s%.2f  %s", sign, r.weight, r.feat))
        end
    else
        table.insert(lines, "  (No strong category signals)")
    end
    detailsDialog.body:SetText(table.concat(lines, "\n"))
    detailsDialog:Show()
end

---------------------------------------------------------------------------
-- Native Right-Click Context Menu (MenuUtil.CreateContextMenu)
---------------------------------------------------------------------------

local function OpenRowContextMenu(row, entry)
    if not entry or not _G.MenuUtil or type(_G.MenuUtil.CreateContextMenu) ~= "function" then
        return
    end
    local hex = QB.SafeAPI.GetClassHex(entry.senderClass)
    _G.MenuUtil.CreateContextMenu(row, function(_, root)
        root:CreateTitle("|cFF" .. hex .. entry.senderShort .. "|r")
        root:CreateButton("Whisper", function()
            QB.SafeAPI.OpenWhisper(entry.sender)
            QB.Store.MarkWhispered(entry.sender)
        end)
        root:CreateButton("Invite", function()
            QB.SafeAPI.InvitePlayer(entry.sender)
        end)
        root:CreateButton("Check Location (/who)", function()
            QB.SafeAPI.WhoPlayer(entry.sender)
        end)
        root:CreateCheckbox("Favorite",
            function() return QB.Store.IsFavorite(entry.senderKey) end,
            function() QB.Store.ToggleFavorite(entry.senderKey, entry.senderShort) end)
        root:CreateDivider()
        root:CreateButton("Mute Advertiser (This Session)", function()
            QB.Store.MuteSender(entry.senderKey, entry.senderShort, false)
        end)
        root:CreateButton("Mute Advertiser (Permanent)", function()
            QB.Store.MuteSender(entry.senderKey, entry.senderShort, true)
        end)
        root:CreateDivider()
        local moveSub = root:CreateButton("Move to Category")
        for _, cat in ipairs(QB.Data.CATEGORIES) do
            if not cat.isVirtual then
                local cid = cat.id
                moveSub:CreateRadio(cat.label,
                    function() return entry.primary == cid end,
                    function()
                        QB.Classifier.ApplyFeedback(entry, cid)
                        QB.Store.Notify()
                    end)
            end
        end
        root:CreateButton("Listing Details", function()
            ShowListingDetails(entry)
        end)
    end)
end

---------------------------------------------------------------------------
-- Native Filter Dropdown Menu Setup (WowStyle1FilterDropdownTemplate)
---------------------------------------------------------------------------

local function SetupDungeonDropdown()
    if not dungeonDropdown or type(dungeonDropdown.SetupMenu) ~= "function" then return end

    dungeonDropdown:SetupMenu(function(_, root)
        if root.SetScrollMode then
            root:SetScrollMode(400)
        end
        local fs = Window.filterState
        local function selectDungeon(id)
            fs.dungeonId = id
            UpdateDungeonDropdownText()
            if filterDropdown and filterDropdown.ValidateResetState then
                pcall(filterDropdown.ValidateResetState, filterDropdown)
            end
            Window.Refresh()
        end

        root:CreateRadio("All Dungeons",
            function() return (fs.dungeonId or "all") == "all" end,
            function() selectDungeon("all") end)

        local brackets = QB.Data.DUNGEON_BRACKETS or {}
        for _, br in ipairs(brackets) do
            root:CreateDivider()
            root:CreateTitle("|cFF8E887E" .. br.label .. "|r")
            for _, dng in ipairs(QB.Data.DUNGEONS) do
                if dng.minLvl >= br.minStart and dng.minLvl <= br.maxStart then
                    local did = dng.id
                    local lbl = string.format("%s  |cFF888580(%d-%d)|r", dng.name, dng.minLvl, dng.maxLvl)
                    root:CreateRadio(lbl,
                        function() return fs.dungeonId == did end,
                        function() selectDungeon(did) end)
                end
            end
        end
    end)
    UpdateDungeonDropdownText()
end

local function SetupFilterDropdown()
    if not filterDropdown or type(filterDropdown.SetupMenu) ~= "function" then return end

    if filterDropdown.SetIsDefaultCallback then
        filterDropdown:SetIsDefaultCallback(IsDefaultFilter)
    end
    if filterDropdown.SetDefaultCallback then
        filterDropdown:SetDefaultCallback(function()
            ResetTabFilters()
            Window.Refresh()
        end)
    end

    filterDropdown:SetupMenu(function(_, root)
        local fs = Window.filterState
        local tab = fs.tab

        local function addRadio(parent, label, field, val)
            parent:CreateRadio(label,
                function() return fs[field] == val end,
                function() fs[field] = val; Window.Refresh() end)
        end
        local function addCheck(parent, label, field)
            parent:CreateCheckbox(label,
                function() return fs[field] == true end,
                function() fs[field] = not fs[field]; Window.Refresh() end)
        end

        if tab == "all" then
            root:CreateTitle("Category")
            addRadio(root, "All Categories", "subCat", "all")
            for _, cat in ipairs(QB.Data.CATEGORIES) do
                if not cat.isVirtual then
                    addRadio(root, cat.label, "subCat", cat.id)
                end
            end
            root:CreateDivider()
            root:CreateTitle("Intent")
            addRadio(root, "Any Intent", "intent", "all")
            addRadio(root, "Offering Only", "intent", "OFFER")
            addRadio(root, "Seeking Only", "intent", "SEEK")
            root:CreateDivider()
            addCheck(root, "Favorites Only", "favOnly")

        elseif tab == "raids" then
            root:CreateTitle("Raid")
            addRadio(root, "All Raids", "raidId", "all")
            for _, raid in ipairs(QB.Data.RAIDS) do
                addRadio(root, raid.name, "raidId", raid.id)
            end
            root:CreateDivider()
            root:CreateTitle("Requirements")
            addCheck(root, "Need Tank", "needTank")
            addCheck(root, "Need Heal", "needHeal")
            addCheck(root, "Hide Hard-Reserves", "hideHR")
            addCheck(root, "Hide Saved Raids", "hideSaved")
            root:CreateDivider()
            addCheck(root, "Favorites Only", "favOnly")

        elseif tab == "dungeons" then
            root:CreateTitle("Requirements")
            addCheck(root, "Near My Level", "nearLevel")
            addCheck(root, "Need Tank", "needTank")
            addCheck(root, "Need Heal", "needHeal")
            addCheck(root, "Hide Paid Services", "hidePaid")
            root:CreateDivider()
            addCheck(root, "Favorites Only", "favOnly")

        elseif tab == "pvp" then
            root:CreateTitle("Battleground")
            addRadio(root, "All PvP & Battlegrounds", "raidId", "all")
            addRadio(root, "Warsong Gulch (WSG)", "raidId", "bg_wsg")
            addRadio(root, "Arathi Basin (AB)", "raidId", "bg_ab")
            addRadio(root, "Darkspear Islands (DI)", "raidId", "bg_di")
            addRadio(root, "Alterac Valley (AV)", "raidId", "bg_av")
            addRadio(root, "World PvP / Arena", "raidId", "bg_wpvp")
            root:CreateDivider()
            root:CreateTitle("Requirements")
            addCheck(root, "Near My Level", "nearLevel")
            addCheck(root, "Need Tank / FC", "needTank")
            addCheck(root, "Need Heal", "needHeal")
            root:CreateDivider()
            addCheck(root, "Favorites Only", "favOnly")

        elseif tab == "services" then
            root:CreateTitle("Service Type")
            addRadio(root, "All Services & Trade", "subCat", "all")
            addRadio(root, "Tank / Heal Services", "subCat", "services")
            addRadio(root, "Summons & Portals", "subCat", "summons")
            addRadio(root, "Enchanting", "subCat", "enchanting")
            addRadio(root, "Lockboxes", "subCat", "lockboxes")
            addRadio(root, "Professions", "subCat", "crafting")
            addRadio(root, "World Buffs & Layers", "subCat", "buffs")
            addRadio(root, "Trade (WTS / WTB)", "subCat", "trade")
            root:CreateDivider()
            root:CreateTitle("Intent")
            addRadio(root, "Any Intent", "intent", "all")
            addRadio(root, "Offering Only", "intent", "OFFER")
            addRadio(root, "Seeking Only", "intent", "SEEK")
            root:CreateDivider()
            addRadio(root, "Any Role", "svcRole", "all")
            addRadio(root, "Tank", "svcRole", "tank")
            addRadio(root, "Healer", "svcRole", "heal")
            root:CreateDivider()
            addRadio(root, "Summons & Portals", "summonSub", "all")
            addRadio(root, "Summons Only", "summonSub", "summon")
            addRadio(root, "Portals & Food Only", "summonSub", "portal")
            root:CreateDivider()
            addCheck(root, "Favorites Only", "favOnly")

        elseif tab == "guilds" then
            root:CreateTitle("Guild Style")
            addRadio(root, "All Guild Styles", "guildVibe", "all")
            addRadio(root, "Casual / Leveling", "guildVibe", "casual")
            addRadio(root, "Semi-HC", "guildVibe", "semihc")
            addRadio(root, "Hardcore", "guildVibe", "hardcore")
            addRadio(root, "PvP", "guildVibe", "pvp")
            root:CreateDivider()
            addCheck(root, "Favorites Only", "favOnly")
        end
    end)
end

---------------------------------------------------------------------------
-- Detail Pane & Bottom Action Bar Sync
---------------------------------------------------------------------------

local function UpdateDetailAndActions()
    local entry = GetSelectedEntry()
    local now = QB.SafeAPI.Now()

    if entry then
        local hex = QB.SafeAPI.GetClassHex(entry.senderClass)
        local age = math.max(0, now - (entry.lastSeen or now))
        local parts = {
            "|cFF" .. hex .. entry.senderShort .. "|r",
        }
        local locLabel = QB.Store.FormatLocationLabel(entry)
        if locLabel then
            table.insert(parts, locLabel)
        end
        table.insert(parts, entry.channelBase or "Channel")
        table.insert(parts, QB.SafeAPI.FormatAge(age) .. " ago")
        local wAge = QB.Store.GetWhisperedAge(entry.senderKey, now)
        if wAge then
            table.insert(parts, "Whispered " .. QB.SafeAPI.FormatAge(wAge) .. " ago")
        end
        if entry.repostCount and entry.repostCount > 1 then
            table.insert(parts, "Updated ×" .. entry.repostCount)
        end
        detailHeader:SetText(table.concat(parts, "  ·  "))
        detailBody:SetText(entry.rawText or "")
        whisperBtn:SetEnabled(true)
        inviteBtn:SetEnabled(true)
    else
        detailHeader:SetText("")
        detailBody:SetText("|cFF888580Select a listing to view details or whisper.|r")
        whisperBtn:SetEnabled(false)
        inviteBtn:SetEnabled(false)
    end
end

---------------------------------------------------------------------------
-- Virtualized Row Initializer (WowScrollBoxList)
---------------------------------------------------------------------------

local function UpdateRowSelectionVisuals()
    if not scrollBox or type(scrollBox.ForEachFrame) ~= "function" then return end
    scrollBox:ForEachFrame(function(row)
        if row.selTex and row.entry then
            row.selTex:SetShown(row.entry.key == selectedKey)
        end
    end)
end

local function InitRow(row, entry)
    if not row._qbInit then
        row._qbInit = true
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        if row.SetHighlightAtlas then
            pcall(row.SetHighlightAtlas, row, "search-highlight")
        else
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetTexture("Interface\\Buttons\\UI-Listbox-Highlight")
            hl:SetBlendMode("ADD")
            hl:SetAlpha(0.35)
        end

        local stripe = row:CreateTexture(nil, "BACKGROUND")
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, 0.025)
        row.stripe = stripe

        local sel = row:CreateTexture(nil, "BORDER")
        sel:SetAllPoints()
        sel:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        sel:SetBlendMode("ADD")
        sel:SetVertexColor(1, 0.85, 0.35, 0.55)
        sel:Hide()
        row.selTex = sel

        local nameFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameFS:SetPoint("LEFT", 6, 0)
        nameFS:SetWidth(118)
        nameFS:SetJustifyH("LEFT")
        nameFS:SetWordWrap(false)
        row.nameFS = nameFS

        local actFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        actFS:SetPoint("LEFT", nameFS, "RIGHT", 6, 0)
        actFS:SetWidth(130)
        actFS:SetJustifyH("LEFT")
        actFS:SetWordWrap(false)
        actFS:SetTextColor(0.95, 0.84, 0.52)
        row.actFS = actFS

        local locFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        locFS:SetPoint("LEFT", actFS, "RIGHT", 6, 0)
        locFS:SetWidth(104)
        locFS:SetJustifyH("LEFT")
        locFS:SetWordWrap(false)
        locFS:SetTextColor(0.76, 0.78, 0.80)
        row.locFS = locFS

        local ageFS = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        ageFS:SetPoint("RIGHT", -6, 0)
        ageFS:SetWidth(38)
        ageFS:SetJustifyH("RIGHT")
        ageFS:SetWordWrap(false)
        row.ageFS = ageFS

        local msgFS = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        msgFS:SetPoint("LEFT", locFS, "RIGHT", 6, 0)
        msgFS:SetPoint("RIGHT", ageFS, "LEFT", -6, 0)
        msgFS:SetJustifyH("LEFT")
        msgFS:SetWordWrap(false)
        msgFS:SetTextColor(0.90, 0.89, 0.86)
        row.msgFS = msgFS

        row:SetScript("OnClick", function(self, button)
            if not self.entry then return end
            selectedKey = self.entry.key
            UpdateRowSelectionVisuals()
            UpdateDetailAndActions()
            if button == "RightButton" then
                OpenRowContextMenu(self, self.entry)
            else
                QB.SafeAPI.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
            end
        end)

        row:SetScript("OnDoubleClick", function(self)
            if not self.entry then return end
            QB.SafeAPI.OpenWhisper(self.entry.sender)
            QB.Store.MarkWhispered(self.entry.sender)
        end)

        row:SetScript("OnEnter", function(self)
            if not self.entry then return end
            local e = self.entry
            local hex = QB.SafeAPI.GetClassHex(e.senderClass)
            local age = math.max(0, QB.SafeAPI.Now() - (e.lastSeen or QB.SafeAPI.Now()))
            local locLabel = QB.Store.FormatLocationLabel(e)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("|cFF" .. hex .. e.senderShort .. "|r")
            GameTooltip:AddLine(e.rawText or "", 1, 1, 1, true)
            if e.result and e.result.locations and #e.result.locations > 1 then
                GameTooltip:AddLine("Locations: " .. table.concat(e.result.locations, ", "), 0.76, 0.78, 0.80, true)
            elseif locLabel then
                GameTooltip:AddLine("Location: " .. locLabel, 0.76, 0.78, 0.80)
            end
            GameTooltip:AddLine((e.channelBase or "Channel") .. " · " .. QB.SafeAPI.FormatAge(age) .. " ago", 0.65, 0.65, 0.65)
            GameTooltip:Show()
        end)

        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end

    row.entry = entry
    local now = QB.SafeAPI.Now()
    local age = math.max(0, now - (entry.lastSeen or now))
    local dimAge = (QB.db and QB.db.listingDimAge) or 300
    local isFav = QB.Store.IsFavorite(entry.senderKey)
    local hex = QB.SafeAPI.GetClassHex(entry.senderClass)
    local star = isFav and "|cFFFFD100★ |r" or ""
    local locLabel = QB.Store.FormatLocationLabel(entry)

    row.nameFS:SetText(star .. "|cFF" .. hex .. entry.senderShort .. "|r")
    row.actFS:SetText(QB.Store.FormatActivityLabel(entry))
    if locLabel then
        row.locFS:SetText(locLabel)
        row.locFS:SetTextColor(0.76, 0.78, 0.80)
    else
        row.locFS:SetText("—")
        row.locFS:SetTextColor(0.50, 0.48, 0.45)
    end
    row.msgFS:SetText(entry.rawText or "")
    row.ageFS:SetText(QB.SafeAPI.FormatAge(age))
    row:SetAlpha(age >= dimAge and 0.58 or 1.0)
    row.selTex:SetShown(entry.key == selectedKey)

    local idx = entry._rowIndex or 1
    row.stripe:SetShown((idx % 2) == 0)
end

---------------------------------------------------------------------------
-- Refresh List, Selection & Footer Count
---------------------------------------------------------------------------

local function FormatHiddenSummary(includeSession)
    local hidden = (QB.Store and QB.Store.blockedCount) or 0
    local str = includeSession
        and string.format("%d hidden this session", hidden)
        or string.format("%d hidden", hidden)
    if QB.db and QB.db.paused then
        str = str .. "  ·  Paused"
    end
    return str
end

local function RefreshFilterMatrix()
    local policies = (QB.db and QB.db.policies) or QB.DEFAULTS.policies
    for i = 1, #filterPolicyRows do
        local r = filterPolicyRows[i]
        local pol = policies[r.catId] or "DEDUPE"
        r.cbShow:SetChecked(pol == "ALWAYS_SHOW")
        r.cbQuiet:SetChecked(pol == "DEDUPE")
        r.cbSilence:SetChecked(pol == "BOARD_ONLY")
    end
    if filterStatsText then
        filterStatsText:SetText(FormatHiddenSummary(true))
    end
end

function Window.SetAllAdPolicies(mode)
    if not QB.db then return end
    QB.db.policies = QB.db.policies or {}
    for _, cat in ipairs(QB.Data.CATEGORIES) do
        if not cat.isVirtual and cat.id ~= "other" then
            if cat.id == "buffs" then
                QB.db.policies[cat.id] = "ALWAYS_SHOW"
            else
                QB.db.policies[cat.id] = mode
            end
        end
    end
    RefreshFilterMatrix()
end

function Window.Refresh()
    if not mainFrame or not mainFrame:IsShown() then
        needsRefresh = true
        return
    end
    needsRefresh = false

    if Window.filterState.tab == "filters" then
        RefreshFilterMatrix()
        return
    end

    cachedEntries = QB.Store.Query(Window.filterState)
    for i = 1, #cachedEntries do
        cachedEntries[i]._rowIndex = i
    end

    if selectedKey and not GetSelectedEntry() then
        selectedKey = cachedEntries[1] and cachedEntries[1].key or nil
    elseif not selectedKey and cachedEntries[1] then
        selectedKey = cachedEntries[1].key
    end

    if scrollBox and type(_G.CreateDataProvider) == "function" then
        local dp = _G.CreateDataProvider(cachedEntries)
        local retain = _G.ScrollBoxConstants and _G.ScrollBoxConstants.RetainScrollPosition
        scrollBox:SetDataProvider(dp, retain)
    end

    emptyText:SetShown(#cachedEntries == 0)
    local n = #cachedEntries
    local listStr = (n == 1) and "1 listing" or (tostring(n) .. " listings")
    countText:SetText(listStr .. "  ·  " .. FormatHiddenSummary(false))
    UpdateDetailAndActions()
end

---------------------------------------------------------------------------
-- Build Native Blizzard PortraitFrameTemplate Window
---------------------------------------------------------------------------

local function SelectBottomTab(tabId)
    Window.filterState.tab = tabId
    ResetTabFilters()
    local tabDef = QB.Data.NATIVE_TAB_BY_ID[tabId] or QB.Data.NATIVE_TABS[1]
    local isFilters = tabDef.isFilters == true

    if mainFrame and mainFrame.SetTitle then
        mainFrame:SetTitle(tabDef.title)
    elseif mainFrame and mainFrame.TitleText then
        mainFrame.TitleText:SetText(tabDef.title)
    end
    for i = 1, #bottomTabs do
        local tb = bottomTabs[i]
        if tb._tabId == tabId then
            if PanelTemplates_SelectTab then PanelTemplates_SelectTab(tb) end
        else
            if PanelTemplates_DeselectTab then PanelTemplates_DeselectTab(tb) end
        end
    end

    for i = 1, #browseWidgets do
        browseWidgets[i]:SetShown(not isFilters)
    end
    if filtersPanel then
        filtersPanel:SetShown(isFilters)
    end

    local isDungeons = (not isFilters) and (tabId == "dungeons")
    if searchBox and filterDropdown then
        if isDungeons and dungeonDropdown then
            searchBox:SetSize(185, 20)
            dungeonDropdown:Show()
            filterDropdown:ClearAllPoints()
            filterDropdown:SetPoint("LEFT", dungeonDropdown, "RIGHT", 8, 0)
            SetupDungeonDropdown()
        else
            searchBox:SetSize(230, 20)
            if dungeonDropdown then dungeonDropdown:Hide() end
            filterDropdown:ClearAllPoints()
            filterDropdown:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
        end
    end

    if not isFilters then
        SetupFilterDropdown()
    end
    Window.Refresh()
end

function Window.Build()
    if mainFrame then return mainFrame end

    local f = CreateFrame("Frame", "QuietBoardFrame", UIParent, "PortraitFrameTemplate")
    f:SetSize(720, 470)
    f:SetPoint("CENTER")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)

    if f.SetTitle then
        f:SetTitle("Bulletin Board")
    elseif f.TitleText then
        f.TitleText:SetText("Bulletin Board")
    end
    if f.SetPortraitToAsset then
        f:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Note_02")
    elseif f.SetPortraitTextureRaw then
        f:SetPortraitTextureRaw("Interface\\Icons\\INV_Misc_Note_02")
    end

    -- Native Blizzard UIPanel docking + Escape fallback
    if _G.UIPanelWindows then
        _G.UIPanelWindows["QuietBoardFrame"] = { area = "left", pushable = 1, whileDead = 1 }
    end
    if _G.UISpecialFrames then
        table.insert(_G.UISpecialFrames, "QuietBoardFrame")
    end

    -- Top Filter Strip: SearchBoxTemplate + WowStyle1FilterDropdownTemplate (Calm, 2 controls only)
    searchBox = CreateFrame("EditBox", "QuietBoardSearchBox", f, "SearchBoxTemplate")
    searchBox:SetSize(230, 20)
    searchBox:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -32)
    searchBox:SetAutoFocus(false)
    searchBox:SetScript("OnTextChanged", function(self)
        if _G.SearchBoxTemplate_OnTextChanged then
            _G.SearchBoxTemplate_OnTextChanged(self)
        end
        Window.filterState.search = self:GetText() or ""
        Window.Refresh()
    end)

    dungeonDropdown = CreateFrame("DropdownButton", "QuietBoardDungeonDropdown", f, "WowStyle1DropdownTemplate")
    dungeonDropdown:SetSize(205, 22)
    dungeonDropdown:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
    dungeonDropdown:Hide()

    filterDropdown = CreateFrame("DropdownButton", "QuietBoardFilterDropdown", f, "WowStyle1FilterDropdownTemplate")
    filterDropdown:SetSize(96, 22)
    filterDropdown:SetPoint("LEFT", searchBox, "RIGHT", 8, 0)
    filterDropdown:SetText("Filter")

    -- Main Listing Inset (InsetFrameTemplate)
    local listInset = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    listInset:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -60)
    listInset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 114)

    -- Subtle Native Column Header Strip
    local colBg = listInset:CreateTexture(nil, "ARTWORK")
    colBg:SetPoint("TOPLEFT", 3, -3)
    colBg:SetPoint("TOPRIGHT", -3, -3)
    colBg:SetHeight(20)
    colBg:SetColorTexture(0, 0, 0, 0.35)

    local colLine = listInset:CreateTexture(nil, "OVERLAY")
    colLine:SetPoint("TOPLEFT", colBg, "BOTTOMLEFT", 0, 0)
    colLine:SetPoint("TOPRIGHT", colBg, "BOTTOMRIGHT", 0, 0)
    colLine:SetHeight(1)
    colLine:SetColorTexture(0.45, 0.40, 0.30, 0.55)

    local function makeColHeader(label, sortKey, anchorPt, xOff, width, justify)
        local b = CreateFrame("Button", nil, listInset)
        b:SetSize(width, 20)
        b:SetPoint(anchorPt, listInset, anchorPt, xOff, -3)
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetAllPoints()
        fs:SetJustifyH(justify or "LEFT")
        fs:SetText(label)
        if sortKey then
            b:SetScript("OnClick", function()
                if Window.filterState.sortKey == sortKey then
                    Window.filterState.sortAsc = not Window.filterState.sortAsc
                else
                    Window.filterState.sortKey = sortKey
                    Window.filterState.sortAsc = true
                end
                QB.SafeAPI.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
                Window.Refresh()
            end)
        end
        return b
    end

    makeColHeader("Player",       "sender",   "TOPLEFT",  10, 118, "LEFT")
    makeColHeader("Activity",     "activity", "TOPLEFT", 134, 130, "LEFT")
    makeColHeader("Location",     "location", "TOPLEFT", 270, 104, "LEFT")
    makeColHeader("Announcement", nil,        "TOPLEFT", 380, 240, "LEFT")
    makeColHeader("Age",          "age",      "TOPRIGHT", -28, 42, "RIGHT")

    -- Virtualized Native WowScrollBoxList + MinimalScrollBar
    scrollBox = CreateFrame("Frame", "QuietBoardScrollBox", listInset, "WowScrollBoxList")
    scrollBox:SetPoint("TOPLEFT", 4, -25)
    scrollBox:SetPoint("BOTTOMRIGHT", -22, 4)

    scrollBar = CreateFrame("EventFrame", "QuietBoardScrollBar", listInset, "MinimalScrollBar")
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, -2)
    scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 2)

    local view = _G.CreateScrollBoxListLinearView()
    view:SetElementExtent(24)
    view:SetElementInitializer("Button", InitRow)
    _G.ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, view)

    emptyText = listInset:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    emptyText:SetPoint("CENTER", 0, -8)
    emptyText:SetText("No listings match the current filter.")

    -- Bottom Detail Inset (Full verbatim text + clickable hyperlinks)
    local detailInset = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    detailInset:SetPoint("TOPLEFT", listInset, "BOTTOMLEFT", 0, -4)
    detailInset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 36)
    detailInset:SetHyperlinksEnabled(true)

    detailInset:SetScript("OnHyperlinkEnter", function(self, link)
        if not link then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        pcall(GameTooltip.SetHyperlink, GameTooltip, link)
        GameTooltip:Show()
    end)
    detailInset:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    detailInset:SetScript("OnHyperlinkClick", function(self, link, text, button)
        if IsShiftKeyDown() and HandleModifiedItemClick then
            pcall(HandleModifiedItemClick, text or link)
        elseif SetItemRef then
            pcall(SetItemRef, link, text, button, self)
        end
    end)

    detailHeader = detailInset:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    detailHeader:SetPoint("TOPLEFT", 10, -7)
    detailHeader:SetPoint("TOPRIGHT", -10, -7)
    detailHeader:SetJustifyH("LEFT")
    detailHeader:SetWordWrap(false)

    detailBody = detailInset:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detailBody:SetPoint("TOPLEFT", 10, -23)
    detailBody:SetPoint("BOTTOMRIGHT", -10, 6)
    detailBody:SetJustifyH("LEFT")
    detailBody:SetJustifyV("TOP")
    detailBody:SetSpacing(2)

    -- Bottom Action Bar (Calm count left, 2 primary native red buttons right)
    countText = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countText:SetPoint("BOTTOMLEFT", 12, 11)
    countText:SetText("0 listings  ·  0 hidden")

    inviteBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    inviteBtn:SetSize(88, 22)
    inviteBtn:SetPoint("BOTTOMRIGHT", -10, 8)
    inviteBtn:SetText("Invite")
    inviteBtn:SetScript("OnClick", function()
        local e = GetSelectedEntry()
        if e then QB.SafeAPI.InvitePlayer(e.sender) end
    end)

    whisperBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    whisperBtn:SetSize(102, 22)
    whisperBtn:SetPoint("RIGHT", inviteBtn, "LEFT", -4, 0)
    whisperBtn:SetText("Whisper")
    whisperBtn:SetScript("OnClick", function()
        local e = GetSelectedEntry()
        if e then
            QB.SafeAPI.OpenWhisper(e.sender)
            QB.Store.MarkWhispered(e.sender)
        end
    end)

    browseWidgets = { searchBox, filterDropdown, listInset, detailInset, countText, whisperBtn, inviteBtn }

    -----------------------------------------------------------------------
    -- 5th Tab: Native Chat Filters Matrix (Always Show / Quiet / Silence)
    -----------------------------------------------------------------------
    filtersPanel = CreateFrame("Frame", nil, f)
    filtersPanel:SetAllPoints(f)

    local allQuietBtn = CreateFrame("Button", nil, filtersPanel, "UIPanelButtonTemplate")
    allQuietBtn:SetSize(96, 22)
    allQuietBtn:SetPoint("TOPLEFT", filtersPanel, "TOPLEFT", 62, -32)
    allQuietBtn:SetText("All Quiet")
    allQuietBtn:SetScript("OnClick", function()
        QB.SafeAPI.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
        Window.SetAllAdPolicies("DEDUPE")
    end)

    local silenceAllBtn = CreateFrame("Button", nil, filtersPanel, "UIPanelButtonTemplate")
    silenceAllBtn:SetSize(102, 22)
    silenceAllBtn:SetPoint("LEFT", allQuietBtn, "RIGHT", 6, 0)
    silenceAllBtn:SetText("Silence All")
    silenceAllBtn:SetScript("OnClick", function()
        QB.SafeAPI.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
        Window.SetAllAdPolicies("BOARD_ONLY")
    end)

    filterStatsText = filtersPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    filterStatsText:SetPoint("TOPRIGHT", filtersPanel, "TOPRIGHT", -12, -37)
    filterStatsText:SetJustifyH("RIGHT")
    filterStatsText:SetText("0 hidden this session")

    local fInset = CreateFrame("Frame", nil, filtersPanel, "InsetFrameTemplate")
    fInset:SetPoint("TOPLEFT", filtersPanel, "TOPLEFT", 8, -60)
    fInset:SetPoint("BOTTOMRIGHT", filtersPanel, "BOTTOMRIGHT", -8, 36)

    local fHdrBg = fInset:CreateTexture(nil, "ARTWORK")
    fHdrBg:SetPoint("TOPLEFT", 3, -3)
    fHdrBg:SetPoint("TOPRIGHT", -3, -3)
    fHdrBg:SetHeight(22)
    fHdrBg:SetColorTexture(0, 0, 0, 0.35)

    local fHdrLine = fInset:CreateTexture(nil, "OVERLAY")
    fHdrLine:SetPoint("TOPLEFT", fHdrBg, "BOTTOMLEFT", 0, 0)
    fHdrLine:SetPoint("TOPRIGHT", fHdrBg, "BOTTOMRIGHT", 0, 0)
    fHdrLine:SetHeight(1)
    fHdrLine:SetColorTexture(0.45, 0.40, 0.30, 0.55)

    local function makeFilterHdr(text, xLeft, width, justify)
        local fs = fInset:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", fInset, "TOPLEFT", xLeft, -7)
        fs:SetWidth(width)
        fs:SetJustifyH(justify or "CENTER")
        fs:SetText(text)
    end
    makeFilterHdr("Category",     14, 270, "LEFT")
    makeFilterHdr("Always Show", 315, 105, "CENTER")
    makeFilterHdr("Quiet (1x)",  440, 105, "CENTER")
    makeFilterHdr("Silence",     565, 105, "CENTER")

    filterPolicyRows = {}
    local rowY = -28
    local rowIdx = 0
    for _, cat in ipairs(QB.Data.CATEGORIES) do
        if not cat.isVirtual and cat.id ~= "other" then
            rowIdx = rowIdx + 1
            local cid = cat.id
            local rFrame = CreateFrame("Frame", nil, fInset)
            rFrame:SetHeight(30)
            rFrame:SetPoint("TOPLEFT", fInset, "TOPLEFT", 4, rowY)
            rFrame:SetPoint("TOPRIGHT", fInset, "TOPRIGHT", -4, rowY)

            if (rowIdx % 2) == 0 then
                local stripe = rFrame:CreateTexture(nil, "BACKGROUND")
                stripe:SetAllPoints()
                stripe:SetColorTexture(1, 1, 1, 0.025)
            end

            local lbl = rFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            lbl:SetPoint("LEFT", rFrame, "LEFT", 10, 0)
            lbl:SetWidth(235)
            lbl:SetJustifyH("LEFT")
            lbl:SetText(cat.label)

            local function makeModeCheck(xCenter, policyVal, tipText)
                local cb = CreateFrame("CheckButton", nil, rFrame, "UICheckButtonTemplate")
                cb:SetSize(24, 24)
                cb:SetPoint("CENTER", rFrame, "LEFT", xCenter, 0)
                cb:SetScript("OnClick", function()
                    if QB.db then
                        QB.db.policies = QB.db.policies or {}
                        QB.db.policies[cid] = policyVal
                    end
                    QB.SafeAPI.PlaySound("IG_MAINMENU_OPTION_CHECKBOX_ON", 856)
                    RefreshFilterMatrix()
                end)
                cb:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(cat.label, 1, 0.82, 0)
                    GameTooltip:AddLine(tipText, 1, 1, 1, true)
                    GameTooltip:Show()
                end)
                cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
                return cb
            end

            local cbShow    = makeModeCheck(363, "ALWAYS_SHOW", "Always Show: never hide these messages in chat (still indexed on the Bulletin Board).")
            local cbQuiet   = makeModeCheck(488, "DEDUPE",      "Quiet (1x): show the first post in chat, hide repeated announcements while refreshing the board.")
            local cbSilence = makeModeCheck(613, "BOARD_ONLY",  "Silence: hide confirmed ads even on the first post while still capturing them on the Bulletin Board.")

            table.insert(filterPolicyRows, {
                catId = cid,
                cbShow = cbShow,
                cbQuiet = cbQuiet,
                cbSilence = cbSilence,
            })
            rowY = rowY - 30
        end
    end

    local filterFootnote = filtersPanel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    filterFootnote:SetPoint("BOTTOMLEFT", filtersPanel, "BOTTOMLEFT", 12, 11)
    filterFootnote:SetText("Silence hides confirmed ads on the first post while keeping them on the Bulletin Board.")

    filtersPanel:Hide()

    -- 7 Hanging Native Bottom Tabs (PanelTabButtonTemplate)
    local prevTab = nil
    for i = 1, #QB.Data.NATIVE_TABS do
        local td = QB.Data.NATIVE_TABS[i]
        local tab = CreateFrame("Button", "QuietBoardFrameTab" .. i, f, "PanelTabButtonTemplate")
        if i == 1 then
            tab:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, -30)
        else
            tab:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        end
        tab:SetClampedToScreen(true)
        if tab.Text then tab.Text:SetText(td.label) else tab:SetText(td.label) end
        tab._tabId = td.id
        tab:SetScript("OnClick", function()
            QB.SafeAPI.PlaySound("IG_CHARACTER_INFO_TAB", 841)
            SelectBottomTab(td.id)
        end)
        bottomTabs[i] = tab
        prevTab = tab
    end

    f:SetScript("OnShow", function()
        QB.SafeAPI.PlaySound("IG_CHARACTER_INFO_OPEN", 839)
        SetupFilterDropdown()
        if Window.filterState.tab == "dungeons" then
            SetupDungeonDropdown()
        end
        Window.Refresh()
    end)
    f:SetScript("OnHide", function()
        QB.SafeAPI.PlaySound("IG_CHARACTER_INFO_CLOSE", 840)
    end)
    f:SetScript("OnUpdate", function(_, elapsed)
        lastAgeTick = lastAgeTick + elapsed
        if lastAgeTick >= 1.0 then
            lastAgeTick = 0
            if needsRefresh then
                Window.Refresh()
            else
                -- Refresh visible relative timestamps cleanly
                Window.Refresh()
            end
        end
    end)

    f:Hide()
    mainFrame = f

    SelectBottomTab("all")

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

function Window.Show()
    local f = Window.Build()
    if InCombatLockdown and InCombatLockdown() then
        f:Show()
    elseif type(_G.ShowUIPanel) == "function" then
        pcall(_G.ShowUIPanel, f)
    else
        f:Show()
    end
end

function Window.Hide()
    if not mainFrame then return end
    if InCombatLockdown and InCombatLockdown() then
        mainFrame:Hide()
    elseif type(_G.HideUIPanel) == "function" then
        pcall(_G.HideUIPanel, mainFrame)
    else
        mainFrame:Hide()
    end
end

function Window.Toggle()
    local f = Window.Build()
    if f:IsShown() then Window.Hide() else Window.Show() end
end
