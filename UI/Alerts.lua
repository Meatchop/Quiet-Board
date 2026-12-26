local _, QB = ...

local Alerts = {}
QB.Alerts = Alerts

local toastFrame = nil
local minimapBtn = nil
local toastHideAt = 0

---------------------------------------------------------------------------
-- Native Addon Compartment Handlers (Referenced by QuietBoard.toc)
---------------------------------------------------------------------------

function _G.QuietBoard_OnAddonCompartmentClick(_, buttonName)
    if buttonName == "RightButton" then
        if QB.Settings and QB.Settings.Open then QB.Settings.Open() end
    else
        if QB.Window and QB.Window.Toggle then QB.Window.Toggle() end
    end
end

local function FormatTooltipStats()
    local n = #QB.Store.entryList
    local hidden = QB.Store.blockedCount or 0
    return string.format("%d active listings  ·  %d hidden", n, hidden)
end

function _G.QuietBoard_OnAddonCompartmentEnter(_, menuButtonFrame)
    GameTooltip:SetOwner(menuButtonFrame, "ANCHOR_LEFT")
    GameTooltip:AddLine("Bulletin Board", 1, 0.82, 0)
    GameTooltip:AddLine(FormatTooltipStats(), 1, 1, 1)
    GameTooltip:AddLine("Left-click: Open  |  Right-click: Options", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function _G.QuietBoard_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

---------------------------------------------------------------------------
-- Native Blizzard DialogBox Watchlist Toast Notification
---------------------------------------------------------------------------

local function EnsureToast()
    if toastFrame then return toastFrame end
    local pos = (QB.db and QB.db.toastPos) or QB.DEFAULTS.toastPos

    local f = CreateFrame("Frame", "QuietBoardWatchToast", UIParent, QB.SafeAPI.BackdropTemplate())
    f:SetSize(380, 76)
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

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 24,
            insets = { left = 6, right = 6, top = 6, bottom = 6 },
        })
    end

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() f:Hide() end)

    local hdr = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hdr:SetPoint("TOPLEFT", 12, -10)
    hdr:SetPoint("RIGHT", -92, 0)
    hdr:SetJustifyH("LEFT")
    f.headerText = hdr

    local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", 12, -26)
    body:SetPoint("BOTTOMRIGHT", -92, 10)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    f.bodyText = body

    local wBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    wBtn:SetSize(74, 22)
    wBtn:SetPoint("BOTTOMRIGHT", -12, 12)
    wBtn:SetText("Whisper")
    wBtn:SetScript("OnClick", function()
        if f.entry then
            QB.SafeAPI.OpenWhisper(f.entry.sender)
            QB.Store.MarkWhispered(f.entry.sender)
            f:Hide()
        end
    end)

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
    f.headerText:SetText(string.format("|cFFFFD100%s|r — |cFF%s%s|r",
        rule.label or rule.text or "Watchlist", hex, entry.senderShort))
    f.bodyText:SetText(entry.rawText or "")
    toastHideAt = QB.SafeAPI.Now() + 10
    f:Show()

    if (rule.sound ~= false) and QB.db and QB.db.watchlistSound then
        QB.SafeAPI.PlaySound("TELL_MESSAGE", 3081)
    end
end

---------------------------------------------------------------------------
-- Opt-In Minimap Button (Hidden by default; Addon Compartment is default)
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
    bg:SetTexture("Interface\\Icons\\INV_Misc_Note_02")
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
            if QB.Settings and QB.Settings.Open then QB.Settings.Open() end
        else
            if QB.Window and QB.Window.Toggle then QB.Window.Toggle() end
        end
    end)

    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Bulletin Board", 1, 0.82, 0)
        GameTooltip:AddLine(FormatTooltipStats(), 1, 1, 1)
        GameTooltip:AddLine("Left-click: Open  |  Right-click: Options", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    if dbMM.hide ~= false then b:Hide() end
    minimapBtn = b
    Alerts.UpdateMinimapBadge()
end

function Alerts.UpdateMinimapBadge()
    if not minimapBtn or not minimapBtn.badge then return end
    local n = #QB.Store.entryList
    minimapBtn.badge:SetText(n > 0 and tostring(n) or "")
end

function Alerts.SetMinimapVisible(visible)
    if QB.db and QB.db.minimap then
        QB.db.minimap.hide = not visible
    end
    if minimapBtn then
        minimapBtn:SetShown(visible)
    end
end
