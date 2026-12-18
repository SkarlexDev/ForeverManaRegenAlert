-- ============================================================================
-- ForeverManaRegenAlert - On-screen status bar & tooltip
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local SKLib = FMR.SKLib
local COLORS = FMR.COLORS
local ADDON_NAME = FMR.ADDON_NAME
local DEFAULTS = FMR.DEFAULTS
local FSR_DURATION = FMR.FSR_DURATION
local REGEN_TICK_INTERVAL = FMR.REGEN_TICK_INTERVAL

local barFrame, statusBar, barText

local function ShowBarTooltip(self)
    local db = FMR.db
    if not GameTooltip then return end
    local mp5Text, perSecText = FMR:GetRegenDisplay()

    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:ClearLines()
    GameTooltip:AddLine("Forever Mana Regen Alert", 0.36, 0.78, 1.00)

    if FMR.stateMode == "FULL" then
        GameTooltip:AddLine("State: 100% Mana (Stopped)", 0.45, 0.82, 1.00)
    elseif FMR.stateMode == "FSR" and FMR.lastManaCastTime then
        local left = math.max(0, FSR_DURATION - (GetTime() - FMR.lastManaCastTime))
        local label = FMR:IsTestActive() and "Test 5SR Countdown (%.1fs left)" or "State: 5SR Countdown (%.1fs left)"
        GameTooltip:AddLine(string.format(label, left), 0.70, 0.85, 1.00)
    else
        local label = FMR:IsTestActive() and "State: Test Regen Preview" or "State: Mana Regeneration Active"
        GameTooltip:AddLine(label, 0.25, 0.90, 0.55)
        GameTooltip:AddLine(string.format("Next Tick: %.1fs", FMR:GetTickRemaining()), 0.85, 0.90, 1.00)
    end

    if perSecText then
        GameTooltip:AddLine(string.format("Est. Regen: %s (%s)", mp5Text, perSecText), 0.55, 0.95, 0.75)
    else
        GameTooltip:AddLine("Est. Regen: Hidden / Unavailable", 0.70, 0.70, 0.75)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Type /fmr to open settings.", 1.00, 0.82, 0.00)
    if db and not db.locked then
        GameTooltip:AddLine("Drag to move this bar.", 0.75, 0.75, 0.75)
    end

    GameTooltip:Show()
end

function FMR:InitBar()
    if barFrame then return end

    barFrame = SKLib.UI:FrameBuilder({
        frameName = ADDON_NAME .. "BarFrame",
        parent = UIParent,
        width = DEFAULTS.barWidth,
        height = DEFAULTS.barHeight,
        points = { { DEFAULTS.point, UIParent, DEFAULTS.relativePoint, DEFAULTS.xOfs, DEFAULTS.yOfs } },
        background = COLORS.panel,
        border = COLORS.border,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 10,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    barFrame:SetMovable(true)
    barFrame:EnableMouse(true)
    barFrame:RegisterForDrag("LeftButton")
    barFrame:SetClampedToScreen(true)

    statusBar = CreateFrame("StatusBar", nil, barFrame)
    statusBar:SetPoint("TOPLEFT", 2, -2)
    statusBar:SetPoint("BOTTOMRIGHT", -2, 2)
    statusBar:SetOrientation("HORIZONTAL")
    statusBar:SetMinMaxValues(0, 1)
    statusBar:SetValue(0)
    statusBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    statusBar:SetStatusBarColor(0.22, 58 / 100, 1.00, 0.92)

    barText = SKLib.UI:CreateFont(statusBar, "100% Mana", "GameFontHighlightSmall",
        "CENTER", statusBar, "CENTER", 0, 0, nil, nil, 12)
    barText:SetJustifyH("CENTER")
    barText:SetJustifyV("MIDDLE")

    barFrame:SetScript("OnEnter", ShowBarTooltip)
    barFrame:SetScript("OnLeave", function()
        if GameTooltip then
            GameTooltip:Hide()
        end
    end)

    barFrame:SetScript("OnDragStart", function(self)
        local db = FMR.db
        if db and not db.locked then
            self:StartMoving()
        end
    end)

    barFrame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local db = FMR.db
        if not db then return end
        local point, _, relativePoint, xOfs, yOfs = self:GetPoint(1)
        db.point = point or "CENTER"
        db.relativePoint = relativePoint or "CENTER"
        db.xOfs = xOfs or 0
        db.yOfs = yOfs or 0
    end)

    FMR.barFrame = barFrame
    FMR.statusBar = statusBar
    FMR.barText = barText
end

function FMR:ApplyBarLayout()
    local db = self.db
    if not db or not barFrame then return end

    barFrame:SetSize(db.barWidth, db.barHeight)
    barFrame:ClearAllPoints()
    barFrame:SetPoint(db.point, UIParent, db.relativePoint, db.xOfs, db.yOfs)

    local isVertical = (db.orientation == "VERTICAL")
    statusBar:SetOrientation(isVertical and "VERTICAL" or "HORIZONTAL")
    if barText.SetRotation then
        barText:SetRotation(0)
    end

    if self.settingsFrame and self.settingsFrame.Refresh then
        self.settingsFrame.Refresh()
    end

    if db.hidden then
        barFrame:Hide()
        return
    end

    if db.hideWhenIdle and self.stateMode == "FULL" then
        barFrame:Hide()
    else
        barFrame:Show()
    end
end

function FMR:UpdateBarVisuals()
    local db = self.db
    if not db then return end
    if not barFrame then self:InitBar() end

    if db.hidden then
        barFrame:Hide()
        return
    end

    -- No mana pool -> never show the bar (covers non-mana classes).
    if not self:HasManaPool() then
        barFrame:Hide()
        return
    end

    local isVertical = (db.orientation == "VERTICAL")

    -- Completely stopped when at 100% mana: full green bar, no ticking or animation
    if self.stateMode == "FULL" then
        if db.hideWhenIdle then
            barFrame:Hide()
            return
        end
        barFrame:Show()
        statusBar:SetMinMaxValues(0, 1)
        statusBar:SetValue(1)
        statusBar:SetStatusBarColor(0.16, 0.82, 0.48, 0.92)
        barText:SetText(isVertical and "100%" or "100% Mana")
        return
    end

    if self.stateMode == "FSR" and self.lastManaCastTime then
        local remaining = math.max(0, FSR_DURATION - (GetTime() - self.lastManaCastTime))
        local mp5Text = self:GetRegenDisplay()
        barFrame:Show()
        statusBar:SetMinMaxValues(0, FSR_DURATION)
        statusBar:SetValue(remaining)
        statusBar:SetStatusBarColor(0.22, 0.58, 1.00, 0.92)
        if isVertical then
            barText:SetText(string.format("%.1fs", remaining))
        else
            barText:SetText(string.format("5SR %.1fs  |  %s", remaining, mp5Text))
        end
        return
    end

    -- stateMode == "REGEN"
    local mp5Text = self:GetRegenDisplay()
    local tickLeft = self:GetTickRemaining()
    barFrame:Show()
    statusBar:SetMinMaxValues(0, REGEN_TICK_INTERVAL)
    statusBar:SetValue(REGEN_TICK_INTERVAL - tickLeft)
    statusBar:SetStatusBarColor(0.16, 0.82, 0.48, 0.92)
    if isVertical then
        barText:SetText(string.format("%.1fs", tickLeft))
    else
        barText:SetText(string.format("%s  |  Tick %.1fs", mp5Text, tickLeft))
    end
end
