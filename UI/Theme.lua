local _, QB = ...

local Theme = {}
QB.Theme = Theme

Theme.WHITE = "Interface\\Buttons\\WHITE8X8"

Theme.COLORS = {
    bg          = { 0.08, 0.09, 0.11, 0.96 },
    panel       = { 0.11, 0.12, 0.15, 0.95 },
    sidebar     = { 0.09, 0.10, 0.13, 0.96 },
    rowEven     = { 0.12, 0.13, 0.16, 0.85 },
    rowOdd      = { 0.10, 0.11, 0.14, 0.85 },
    rowHover    = { 0.17, 0.21, 0.27, 0.95 },
    rowUrgent   = { 0.22, 0.17, 0.10, 0.92 },
    border      = { 0.24, 0.27, 0.33, 0.95 },
    accent      = { 0.40, 0.85, 0.94, 1.00 },
    accentDim   = { 0.20, 0.44, 0.52, 0.90 },
    text        = { 0.92, 0.94, 0.96, 1.00 },
    textMuted   = { 0.58, 0.62, 0.68, 1.00 },
    textDim     = { 0.44, 0.47, 0.52, 1.00 },
    btnBg       = { 0.16, 0.18, 0.22, 0.95 },
    btnHover    = { 0.23, 0.27, 0.34, 0.98 },
    btnActive   = { 0.20, 0.42, 0.52, 0.98 },
    green       = { 0.35, 0.88, 0.52, 1.00 },
    amber       = { 1.00, 0.78, 0.30, 1.00 },
    red         = { 0.94, 0.42, 0.42, 1.00 },
    purple      = { 0.72, 0.52, 1.00, 1.00 },
}

Theme.POLICY_STYLE = {
    DEDUPE      = { short = "1x",  tip = "Show Once: show first post in chat, hide repeats & refresh board", color = { 0.40, 0.85, 0.94 } },
    BOARD_ONLY  = { short = "Q",   tip = "Board Only (Quiet): hide completely from chat, route to board",    color = { 1.00, 0.68, 0.30 } },
    ALWAYS_SHOW = { short = "All", tip = "Always Show: never hide in chat (still indexed on board)",         color = { 0.45, 0.88, 0.55 } },
}

Theme.POLICY_ORDER = { "DEDUPE", "BOARD_ONLY", "ALWAYS_SHOW" }

function Theme.NextPolicy(cur)
    for i = 1, #Theme.POLICY_ORDER do
        if Theme.POLICY_ORDER[i] == cur then
            return Theme.POLICY_ORDER[(i % #Theme.POLICY_ORDER) + 1]
        end
    end
    return "DEDUPE"
end

function Theme.ApplyBackdrop(frame, bgColor, borderColor)
    if not frame or not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = Theme.WHITE,
        edgeFile = Theme.WHITE,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    local bg = bgColor or Theme.COLORS.panel
    local bd = borderColor or Theme.COLORS.border
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
end

function Theme.CreateButton(parent, width, height, text, fontSize)
    local btn = CreateFrame("Button", nil, parent, QB.SafeAPI.BackdropTemplate())
    btn:SetSize(width, height)
    Theme.ApplyBackdrop(btn, Theme.COLORS.btnBg, Theme.COLORS.border)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    if fontSize then
        local fontPath = fs:GetFont()
        if fontPath then fs:SetFont(fontPath, fontSize, "") end
    end
    fs:SetText(text or "")
    btn.label = fs

    btn.SetActive = function(self, active)
        self._active = active and true or false
        local c = self._active and Theme.COLORS.btnActive or Theme.COLORS.btnBg
        local b = self._active and Theme.COLORS.accent or Theme.COLORS.border
        if self.SetBackdropColor then
            self:SetBackdropColor(c[1], c[2], c[3], c[4])
            self:SetBackdropBorderColor(b[1], b[2], b[3], b[4])
        end
    end

    btn:SetScript("OnEnter", function(self)
        if not self._active and self.SetBackdropColor then
            local c = Theme.COLORS.btnHover
            self:SetBackdropColor(c[1], c[2], c[3], c[4])
        end
        if self._tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self._tooltip, 0.92, 0.94, 0.96, 1, true)
            GameTooltip:Show()
        end
    end)

    btn:SetScript("OnLeave", function(self)
        local c = self._active and Theme.COLORS.btnActive or Theme.COLORS.btnBg
        if self.SetBackdropColor then
            self:SetBackdropColor(c[1], c[2], c[3], c[4])
        end
        if self._tooltip then GameTooltip:Hide() end
    end)

    return btn
end

function Theme.CreateEditBox(parent, width, height, placeholder)
    local box = CreateFrame("EditBox", nil, parent, QB.SafeAPI.BackdropTemplate())
    box:SetSize(width, height)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(6, 6, 0, 0)
    Theme.ApplyBackdrop(box, { 0.06, 0.07, 0.09, 0.98 }, Theme.COLORS.border)

    local ph = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", 7, 0)
    ph:SetText(placeholder or "")
    box.placeholder = ph

    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusGained", function(self)
        if self.SetBackdropBorderColor then
            local c = Theme.COLORS.accent
            self:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
        end
    end)
    box:SetScript("OnEditFocusLost", function(self)
        if self.SetBackdropBorderColor then
            local c = Theme.COLORS.border
            self:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
        end
    end)

    return box
end

function Theme.FormatAge(seconds)
    if not seconds or seconds < 0 then return "0s" end
    if seconds < 60 then
        return string.format("%ds", math.floor(seconds))
    end
    local mins = math.floor(seconds / 60)
    if mins < 60 then
        return string.format("%dm", mins)
    end
    return string.format("%dh", math.floor(mins / 60))
end
