local _, QB = ...

local Menu = {}
QB.ContextMenu = Menu

local menuFrame = nil
local subMenuFrame = nil
local whyFrame = nil

---------------------------------------------------------------------------
-- "Why Matched?" Explainability Popup
---------------------------------------------------------------------------

local function EnsureWhyFrame()
    if whyFrame then return whyFrame end
    local f = CreateFrame("Frame", "QuietBoardWhyFrame", UIParent, QB.SafeAPI.BackdropTemplate())
    f:SetSize(340, 220)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    QB.Theme.ApplyBackdrop(f, QB.Theme.COLORS.bg, QB.Theme.COLORS.accent)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("|cFF66D9EFQuietBoard|r — Semantic Classification Details")
    f.title = title

    local close = QB.Theme.CreateButton(f, 20, 20, "×", 12)
    close:SetPoint("TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() f:Hide() end)

    local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", 12, -34)
    body:SetPoint("BOTTOMRIGHT", -12, 12)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetSpacing(3)
    f.body = body

    whyFrame = f
    return f
end

function Menu.ShowWhyMatched(entry)
    if not entry or not entry.result then return end
    local f = EnsureWhyFrame()
    local res = entry.result
    local catMeta = QB.Data.CATEGORY_BY_ID[entry.primary]
    local catName = catMeta and catMeta.label or entry.primary

    local lines = {}
    table.insert(lines, string.format("|cFF66D9EFPrimary:|r %s (%.0f%%)   |cFF66D9EFIntent:|r %s",
        catName, (entry.confidence or 0) * 100, res.intent or "GENERAL"))

    local matchedNames = {}
    for _, cid in ipairs(res.matchedList or {}) do
        local m = QB.Data.CATEGORY_BY_ID[cid]
        table.insert(matchedNames, string.format("%s (%.0f%%)", m and m.short or cid, (res.scores[cid] or 0) * 100))
    end
    table.insert(lines, "|cFF66D9EFMatched Tags:|r " .. table.concat(matchedNames, ", "))
    table.insert(lines, string.format("|cFF66D9EFSender Class:|r %s   |cFF66D9EFDedupe:|r %s (sim %.2f, ×%d)",
        entry.senderClass or "Unknown", entry.lastDedupeReason or "unique", entry.lastDedupeSim or 0, entry.repostCount or 1))
    table.insert(lines, "")
    table.insert(lines, "|cFFFFCC55Top Semantic Signals:|r")

    if res.reasons and #res.reasons > 0 then
        for i = 1, #res.reasons do
            local r = res.reasons[i]
            local sign = r.weight >= 0 and "|cFF55EE88+" or "|cFFEE6666"
            table.insert(lines, string.format("  %s%.2f|r  %s", sign, r.weight, r.feat))
        end
    else
        table.insert(lines, "  (No strong signals — fell back to Other)")
    end

    f.body:SetText(table.concat(lines, "\n"))
    f:Show()
end

---------------------------------------------------------------------------
-- Custom Dark Context Menu (Taint-Free)
---------------------------------------------------------------------------

function Menu.Hide()
    if menuFrame then menuFrame:Hide() end
    if subMenuFrame then subMenuFrame:Hide() end
end

local function BuildListFrame(name, width)
    local f = CreateFrame("Frame", name, UIParent, QB.SafeAPI.BackdropTemplate())
    f:SetWidth(width)
    f:SetFrameStrata("TOOLTIP")
    f:EnableMouse(true)
    QB.Theme.ApplyBackdrop(f, QB.Theme.COLORS.bg, QB.Theme.COLORS.accent)
    f.buttons = {}
    return f
end

local function PopulateMenu(frame, items)
    for i = 1, #frame.buttons do frame.buttons[i]:Hide() end
    local y = -6
    local rowH = 22
    for i = 1, #items do
        local item = items[i]
        local b = frame.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, frame)
            b:SetHeight(rowH)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(0.24, 0.32, 0.42, 0.65)
            local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetPoint("LEFT", 10, 0)
            fs:SetPoint("RIGHT", -10, 0)
            fs:SetJustifyH("LEFT")
            b.label = fs
            frame.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 4, y)
        b:SetPoint("TOPRIGHT", -4, y)
        b.label:SetText(item.text)
        b:SetScript("OnClick", function()
            if item.onClick then item.onClick() end
            if not item.keepOpen then Menu.Hide() end
        end)
        b:SetScript("OnEnter", function(self)
            if item.onEnter then item.onEnter(self)
            elseif frame == menuFrame and subMenuFrame then subMenuFrame:Hide() end
        end)
        b:Show()
        y = y - rowH
    end
    frame:SetHeight(-y + 6)
end

function Menu.ShowForEntry(entry, anchorFrame)
    if not entry then return end
    if not menuFrame then menuFrame = BuildListFrame("QuietBoardContextMenu", 205) end
    if not subMenuFrame then subMenuFrame = BuildListFrame("QuietBoardContextSubMenu", 170) end
    subMenuFrame:Hide()

    local isFav = QB.Store.IsFavorite(entry.senderKey)

    local function openReclassifySub(btn)
        local subItems = {}
        for _, cat in ipairs(QB.Data.CATEGORIES) do
            if not cat.isVirtual then
                local cid = cat.id
                local mark = (cid == entry.primary) and "|cFF66D9EF• |r" or "   "
                table.insert(subItems, {
                    text = mark .. cat.label,
                    onClick = function()
                        QB.Classifier.ApplyFeedback(entry, cid)
                        QB.Store.Notify()
                        QB.SafeAPI.Print("Learned: reclassified to |cFF66D9EF" .. cat.label .. "|r")
                    end,
                })
            end
        end
        PopulateMenu(subMenuFrame, subItems)
        subMenuFrame:ClearAllPoints()
        subMenuFrame:SetPoint("TOPLEFT", btn, "TOPRIGHT", 2, 6)
        subMenuFrame:Show()
    end

    local items = {
        {
            text = "Whisper " .. entry.senderShort,
            onClick = function()
                QB.SafeAPI.OpenWhisper(entry.sender)
                QB.Store.MarkWhispered(entry.sender)
            end,
        },
        {
            text = "Invite " .. entry.senderShort,
            onClick = function() QB.SafeAPI.InvitePlayer(entry.sender) end,
        },
        {
            text = isFav and "Remove Favorite ★" or "Star as Favorite ★",
            onClick = function() QB.Store.ToggleFavorite(entry.senderKey, entry.senderShort) end,
        },
        {
            text = "Reclassify (Teach Filter)  ›",
            keepOpen = true,
            onEnter = openReclassifySub,
            onClick = function() end,
        },
        {
            text = "|cFF66D9EFWhy Matched? (Inspect)|r",
            onClick = function() Menu.ShowWhyMatched(entry) end,
        },
        {
            text = "|cFFFFAA44Mute Advertiser (Session)|r",
            onClick = function()
                QB.Store.MuteSender(entry.senderKey, entry.senderShort, false)
                QB.SafeAPI.Print("Muted " .. entry.senderShort .. " for this session.")
            end,
        },
        {
            text = "|cFFFF5555Mute Advertiser (Permanent)|r",
            onClick = function()
                QB.Store.MuteSender(entry.senderKey, entry.senderShort, true)
                QB.SafeAPI.Print("Permanently muted " .. entry.senderShort .. " (local QuietBoard mute).")
            end,
        },
    }

    PopulateMenu(menuFrame, items)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    menuFrame:ClearAllPoints()
    menuFrame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    menuFrame:Show()
end
