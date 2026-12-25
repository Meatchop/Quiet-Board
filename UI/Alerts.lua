local _, QB = ...

local Alerts = {}
QB.Alerts = Alerts

local toastFrame = nil
local minimapBtn = nil
local toastHideAt = 0

---------------------------------------------------------------------------
-- Watchlist Sniper Toast Notification
---------------------------------------------------------------------------

local function EnsureToast()
    if toastFrame then return toastFrame end
    local pos = (QB.db and QB.db.toastPos) or QB.DEFAULTS.toastPos

    local f = CreateFrame("Frame", "QuietBoardWatchToast", UIParent, QB.SafeAPI.BackdropTemplate())
    f:SetSize(380, 68)
    f:SetPoint(pos.point or "TOP", UIParent, pos.point or "TOP", pos.x or 0, pos.y or -110)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if QB.db and QB.db.toastPos then
            local pt, _, _, x, y = self:GetPoint()
            QB.db.toastPos.point, QB.db.toastPos.x, QB.db.toastPos.y = pt, math.floor(x), math.floor(y)
        end
    end)
    QB.Theme.ApplyBackdrop(f, { 0.08, 0.11, 0.14, 0.96 }, QB.Theme.COLORS.accent)

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hdr:SetPoint("TOPLEFT", 10, -8)
    hdr:SetPoint("RIGHT", -80, 0)
    hdr:SetJustifyH("LEFT")
    f.headerText = hdr

    local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", 10, -24)
    body:SetPoint("BOTTOMRIGHT", -76, 8)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    f.bodyText = body

    local wBtn = QB.Theme.CreateButton(f, 58, 22, "Whisper", 10)
    wBtn:SetPoint("TOPRIGHT", -8, -12)
    wBtn:SetScript("OnClick", function()
        if f.entry then
            QB.SafeAPI.OpenWhisper(f.entry.sender)
            QB.Store.MarkWhispered(f.entry.sender)
            f:Hide()
        end
    end)

    local dismiss = QB.Theme.CreateButton(f, 58, 18, "Dismiss", 9)
    dismiss:SetPoint("TOP", wBtn, "BOTTOM", 0, -4)
    dismiss:SetScript("OnClick", function() f:Hide() end)

    f:SetScript("OnUpdate", function(self)
        if toastHideAt > 0 and QB.SafeAPI.Now() >= toastHideAt then
            toastHideAt = 0
            self:Hide()
        end
    end)

    f:Hide()
    toastFrame = f
    return f
end

function Alerts.ShowWatchToast(rule, entry)
    local f = EnsureToast()
    f.entry = entry
    local hex = QB.SafeAPI.GetClassHex(entry.senderClass)
    f.headerText:SetText(string.format("|cFF66D9EFWatchlist:|r %s  —  |cFF%s%s|r",
        rule.label or rule.text or "Match", hex, entry.senderShort))
    f.bodyText:SetText(entry.rawText or "")
    toastHideAt = QB.SafeAPI.Now() + 10
    f:Show()

    if (rule.sound ~= false) and QB.db and QB.db.watchlistSound and type(_G.PlaySound) == "function" then
        local soundId = (_G.SOUNDKIT and _G.SOUNDKIT.TELL_MESSAGE) or 3081
        pcall(_G.PlaySound, soundId, "Master")
    end
end

---------------------------------------------------------------------------
-- Draggable Minimap Button with Live Listing Counter
---------------------------------------------------------------------------

local function PositionMinimapButton(btn, angle)
    local radius = 80
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function Alerts.InitMinimapButton()
    if minimapBtn or not _G.Minimap then return end
    local dbMM = (QB.db and QB.db.minimap) or QB.DEFAULTS.minimap

    local b = CreateFrame("Button", "QuietBoardMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER")
    bg:SetTexture("Interface\\Icons\\INV_Misc_Note_06")
    bg:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hl:SetBlendMode("ADD")

    local badge = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    badge:SetPoint("BOTTOMRIGHT", -2, 2)
    badge:SetText("")
    b.badge = badge

    local angle = dbMM.angle or 2.35
    PositionMinimapButton(b, angle)

    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(me)
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local a = math.atan2((cy / scale) - my, (cx / scale) - mx)
            if QB.db and QB.db.minimap then QB.db.minimap.angle = a end
            PositionMinimapButton(me, a)
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            if QB.Settings and QB.Settings.Toggle then QB.Settings.Toggle() end
        else
            if QB.Window and QB.Window.Toggle then QB.Window.Toggle() end
        end
    end)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cFF66D9EFQuietBoard|r  v" .. QB.VERSION)
        GameTooltip:AddLine(string.format("Active listings: %d  ·  Blocked repeats: %d",
            #QB.Store.entryList, QB.Store.blockedCount or 0), 0.85, 0.88, 0.92)
        GameTooltip:AddLine("Left-click: Open listings (/qb)\nRight-click: Settings  ·  Drag: Move", 0.60, 0.65, 0.72)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    if dbMM.hide then b:Hide() end
    minimapBtn = b
    Alerts.UpdateMinimapBadge()
end

function Alerts.UpdateMinimapBadge()
    if not minimapBtn or not minimapBtn.badge then return end
    local n = #QB.Store.entryList
    minimapBtn.badge:SetText(n > 0 and ("|cFF66D9EF" .. tostring(n) .. "|r") or "")
end

function Alerts.SetMinimapVisible(visible)
    if QB.db and QB.db.minimap then
        QB.db.minimap.hide = not visible
    end
    if minimapBtn then
        minimapBtn:SetShown(visible)
    end
end
