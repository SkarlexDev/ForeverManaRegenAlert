local ADDON_NAME = "ForeverManaRegenAlert"
local FSR_DURATION = 5.0
local POWER_TYPE_MANA = 0
local REGEN_TICK_INTERVAL = 2.0

ForeverManaRegenAlertDB = ForeverManaRegenAlertDB or {}

local DEFAULTS = {
    locked = false,
    hidden = false,
    hideWhenIdle = false,
    orientation = "HORIZONTAL", -- "HORIZONTAL" or "VERTICAL"
    barWidth = 240,
    barHeight = 22,
    point = "CENTER",
    relativePoint = "CENTER",
    xOfs = 0,
    yOfs = -140,
}

local db

-- State machine:
-- "FULL"  -> Stopped completely, nothing loading
-- "FSR"   -> 5-second countdown after spending mana
-- "REGEN" -> Active 2s tick bar while recovering spent mana
local stateMode = "FULL"
local lastManaCastTime = nil
local regenAnchorTime = nil
local cachedRegenPerSec = nil
local cachedCastingRegenPerSec = nil
local estimatedManaDeficit = 0
local lastRegenUpdateTime = nil

local widthSlider
local heightSlider

local function PrintLog(msg)
    print("|cff5cc8ff" .. ADDON_NAME .. "|r: " .. msg)
end

local function ApplyDefaults(tbl, defaults)
    for k, v in pairs(defaults) do
        if tbl[k] == nil then
            tbl[k] = v
        end
    end
end

-- Safely extracts a plain, non-secret finite Lua number (or nil)
local function GetSafeNumber(val)
    if type(val) ~= "number" then
        return nil
    end
    local ok, num = pcall(function(x)
        local n = x + 0
        if n ~= n or n == math.huge or n == -math.huge then
            return nil
        end
        return n
    end, val)
    if ok and type(num) == "number" then
        return num
    end
    return nil
end

-- Reads current and max mana if exposed as non-secret numbers
local function ReadManaValues()
    local cur, maxVal

    if C_Manifest and C_Manifest.GetMana then
        local ok, raw = pcall(C_Manifest.GetMana, "player")
        if ok then
            cur = GetSafeNumber(raw)
        end
    end

    if not cur and UnitPower then
        local ok, raw = pcall(UnitPower, "player", POWER_TYPE_MANA)
        if ok then
            cur = GetSafeNumber(raw)
        end
    end

    if UnitPowerMax then
        local ok, raw = pcall(UnitPowerMax, "player", POWER_TYPE_MANA)
        if ok then
            maxVal = GetSafeNumber(raw)
        end
    end

    return cur, maxVal
end

-- Returns exact mana cost (if known) and whether the spell spends mana
local function GetSpellManaCost(spellID)
    if not spellID then
        return false, 0
    end

    local getCostFn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if getCostFn then
        local ok, costs = pcall(getCostFn, spellID)
        if ok and type(costs) == "table" then
            for _, costInfo in ipairs(costs) do
                if costInfo and costInfo.type == POWER_TYPE_MANA then
                    local amt = GetSafeNumber(costInfo.cost) or GetSafeNumber(costInfo.minCost) or 0
                    if amt > 0 then
                        return true, amt
                    end
                end
            end
            return false, 0
        end
    end

    return true, 0
end

-- Safely refreshes cached mana regeneration rate (per second)
local function RefreshRegenRates()
    if GetManaRegen then
        local ok, rawActive, rawCasting = pcall(GetManaRegen)
        if ok then
            local activeNum = GetSafeNumber(rawActive)
            local castingNum = GetSafeNumber(rawCasting)
            if activeNum and activeNum >= 0 and activeNum < 100000 then
                cachedRegenPerSec = activeNum
            end
            if castingNum and castingNum >= 0 and castingNum < 100000 then
                cachedCastingRegenPerSec = castingNum
            end
        end
    end

    if not cachedRegenPerSec and UnitStat then
        local okStat, rawSpirit = pcall(UnitStat, "player", 5)
        local spirit = okStat and GetSafeNumber(rawSpirit) or nil
        if spirit and spirit > 0 and spirit < 50000 then
            cachedRegenPerSec = spirit * 0.25
        end
    end
end

local function GetRegenDisplay()
    RefreshRegenRates()
    local perSec = (stateMode == "REGEN")
        and (cachedRegenPerSec or cachedCastingRegenPerSec)
        or (cachedCastingRegenPerSec or cachedRegenPerSec)

    if type(perSec) == "number" and perSec > 0 then
        return string.format("+%.0f mp5", perSec * 5), string.format("%.1f/s", perSec)
    end

    return "Regen", nil
end

local function SetStateFull()
    stateMode = "FULL"
    lastManaCastTime = nil
    regenAnchorTime = nil
    estimatedManaDeficit = 0
    lastRegenUpdateTime = nil
end

local function GetTickRemaining()
    if stateMode ~= "REGEN" or not regenAnchorTime then
        return 0
    end

    local now = GetTime()
    local rem = REGEN_TICK_INTERVAL - ((now - regenAnchorTime) % REGEN_TICK_INTERVAL)
    if rem <= 0 or rem > REGEN_TICK_INTERVAL then
        return REGEN_TICK_INTERVAL
    end
    return rem
end

-- ============================================================================
-- State Transitions
-- ============================================================================

local function SyncStateMachine()
    local now = GetTime()
    local cur, maxVal = ReadManaValues()

    -- 1. If numeric mana values are readable, use exact check
    if cur and maxVal and maxVal > 0 then
        estimatedManaDeficit = math.max(0, maxVal - cur)
        if cur >= maxVal then
            SetStateFull()
            return
        end
    end

    -- 2. Active 5-second rule countdown after casting a mana spell
    if lastManaCastTime then
        local elapsed = now - lastManaCastTime
        if elapsed >= FSR_DURATION then
            lastManaCastTime = nil
            stateMode = "REGEN"
            regenAnchorTime = now
            lastRegenUpdateTime = now
        else
            stateMode = "FSR"
        end
        return
    end

    -- 3. Active regeneration phase (only runs until estimated deficit is recovered)
    if stateMode == "REGEN" then
        if not cur or not maxVal then
            local dt = lastRegenUpdateTime and (now - lastRegenUpdateTime) or 0
            lastRegenUpdateTime = now
            local rate = cachedRegenPerSec or cachedCastingRegenPerSec or 10
            if rate > 0 and dt > 0 then
                estimatedManaDeficit = math.max(0, estimatedManaDeficit - (rate * dt))
            end
            if estimatedManaDeficit <= 0 then
                SetStateFull()
                return
            end
        end
    end
end

local function OnManaSpellCast(manaCost)
    local now = GetTime()
    lastManaCastTime = now
    regenAnchorTime = nil
    lastRegenUpdateTime = now
    stateMode = "FSR"

    local cur, maxVal = ReadManaValues()
    if cur and maxVal and maxVal > 0 then
        estimatedManaDeficit = math.max(0, maxVal - cur)
    else
        local addedCost = (manaCost and manaCost > 0) and manaCost or 50
        estimatedManaDeficit = estimatedManaDeficit + addedCost
    end
end

-- ============================================================================
-- UI: Status Bar & Tooltip
-- ============================================================================

local barFrame = CreateFrame("Frame", ADDON_NAME .. "BarFrame", UIParent, "BackdropTemplate")
barFrame:SetSize(DEFAULTS.barWidth, DEFAULTS.barHeight)
barFrame:SetPoint(DEFAULTS.point, UIParent, DEFAULTS.relativePoint, DEFAULTS.xOfs, DEFAULTS.yOfs)
barFrame:SetMovable(true)
barFrame:EnableMouse(true)
barFrame:RegisterForDrag("LeftButton")
barFrame:SetClampedToScreen(true)

barFrame:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8x8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false,
    edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
barFrame:SetBackdropColor(0.05, 0.07, 0.11, 0.92)
barFrame:SetBackdropBorderColor(0.28, 0.34, 0.46, 0.95)

local statusBar = CreateFrame("StatusBar", nil, barFrame)
statusBar:SetPoint("TOPLEFT", 2, -2)
statusBar:SetPoint("BOTTOMRIGHT", -2, 2)
statusBar:SetOrientation("HORIZONTAL")
statusBar:SetMinMaxValues(0, 1)
statusBar:SetValue(0)
statusBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
statusBar:SetStatusBarColor(0.22, 0.58, 1.00, 0.92)

local barText = statusBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
barText:SetPoint("CENTER", statusBar, "CENTER", 0, 0)
barText:SetJustifyH("CENTER")
barText:SetJustifyV("MIDDLE")
barText:SetText("100% Mana")

local function ShowBarTooltip(self)
    if not GameTooltip then return end
    local mp5Text, perSecText = GetRegenDisplay()

    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:ClearLines()
    GameTooltip:AddLine("Forever Mana Regen Alert", 0.36, 0.78, 1.00)

    if stateMode == "FULL" then
        GameTooltip:AddLine("State: 100% Mana (Stopped)", 0.45, 0.82, 1.00)
    elseif stateMode == "FSR" and lastManaCastTime then
        local left = math.max(0, FSR_DURATION - (GetTime() - lastManaCastTime))
        GameTooltip:AddLine(string.format("State: 5SR Countdown (%.1fs left)", left), 0.70, 0.85, 1.00)
    else
        GameTooltip:AddLine("State: Mana Regeneration Active", 0.25, 0.90, 0.55)
        GameTooltip:AddLine(string.format("Next Tick: %.1fs", GetTickRemaining()), 0.85, 0.90, 1.00)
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

barFrame:SetScript("OnEnter", ShowBarTooltip)
barFrame:SetScript("OnLeave", function()
    if GameTooltip then
        GameTooltip:Hide()
    end
end)

barFrame:SetScript("OnDragStart", function(self)
    if db and not db.locked then
        self:StartMoving()
    end
end)

barFrame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if not db then return end
    local point, _, relativePoint, xOfs, yOfs = self:GetPoint(1)
    db.point = point or "CENTER"
    db.relativePoint = relativePoint or "CENTER"
    db.xOfs = xOfs or 0
    db.yOfs = yOfs or 0
end)

local function SyncDimensionSliders()
    if not db then return end
    if widthSlider then
        widthSlider:SetValue(db.barWidth)
        if widthSlider.valLabel then
            widthSlider.valLabel:SetText(string.format("%d px", db.barWidth))
        end
    end
    if heightSlider then
        heightSlider:SetValue(db.barHeight)
        if heightSlider.valLabel then
            heightSlider.valLabel:SetText(string.format("%d px", db.barHeight))
        end
    end
end

local function ApplyBarLayout()
    if not db then return end
    local isVertical = (db.orientation == "VERTICAL")

    barFrame:SetSize(db.barWidth, db.barHeight)
    barFrame:ClearAllPoints()
    barFrame:SetPoint(db.point, UIParent, db.relativePoint, db.xOfs, db.yOfs)

    statusBar:SetOrientation(isVertical and "VERTICAL" or "HORIZONTAL")
    if barText.SetRotation then
        barText:SetRotation(0)
    end

    SyncDimensionSliders()

    if db.hidden then
        barFrame:Hide()
        return
    end

    if db.hideWhenIdle and stateMode == "FULL" and db.locked then
        barFrame:Hide()
    else
        barFrame:Show()
    end
end

local function UpdateBarVisuals()
    if not db or db.hidden then
        barFrame:Hide()
        return
    end

    local isVertical = (db.orientation == "VERTICAL")

    -- Completely stopped when at 100% mana: nothing fills or ticks
    -- Completely stopped when at 100% mana: full green bar, no ticking or animation
    if stateMode == "FULL" then
        if db.hideWhenIdle and db.locked then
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

    if stateMode == "FSR" and lastManaCastTime then
        local remaining = math.max(0, FSR_DURATION - (GetTime() - lastManaCastTime))
        local mp5Text = GetRegenDisplay()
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
    local mp5Text = GetRegenDisplay()
    local tickLeft = GetTickRemaining()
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

-- ============================================================================
-- UI: Settings Window (/fmr)
-- ============================================================================

local settingsFrame = CreateFrame("Frame", ADDON_NAME .. "SettingsFrame", UIParent, "BasicFrameTemplateWithInset")
settingsFrame:SetSize(350, 330)
settingsFrame:SetPoint("CENTER")
settingsFrame:SetMovable(true)
settingsFrame:EnableMouse(true)
settingsFrame:RegisterForDrag("LeftButton")
settingsFrame:SetScript("OnDragStart", settingsFrame.StartMoving)
settingsFrame:SetScript("OnDragStop", settingsFrame.StopMovingOrSizing)
settingsFrame:Hide()
table.insert(UISpecialFrames, ADDON_NAME .. "SettingsFrame")

settingsFrame.title = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
settingsFrame.title:SetPoint("TOP", settingsFrame.TitleBg or settingsFrame, "TOP", 0, -5)
settingsFrame.title:SetText("Forever Mana Regen Alert")

local function CreateCheckbox(parent, labelText, yOffset, getFn, setFn)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 22, yOffset)
    cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cb.text:SetPoint("LEFT", cb, "RIGHT", 6, 0)
    cb.text:SetText(labelText)

    cb:SetScript("OnShow", function(self)
        self:SetChecked(getFn() and true or false)
    end)

    cb:SetScript("OnClick", function(self)
        local checked = self:GetChecked() and true or false
        setFn(checked)
        ApplyBarLayout()
        UpdateBarVisuals()
    end)

    return cb
end

local function CreateSlider(parent, labelText, minVal, maxVal, stepVal, yOffset, getFn, setFn)
    local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", 28, yOffset)
    slider:SetSize(290, 17)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(stepVal)
    slider:SetObeyStepOnDrag(true)

    slider.Text:SetText(labelText)
    slider.Low:SetText(tostring(minVal))
    slider.High:SetText(tostring(maxVal))

    local valLabel = slider:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    valLabel:SetPoint("TOP", slider, "BOTTOM", 0, -2)
    slider.valLabel = valLabel

    local function RefreshLabel(v)
        valLabel:SetText(string.format("%d px", v))
    end

    slider:SetScript("OnShow", function(self)
        local v = getFn() or minVal
        self:SetValue(v)
        RefreshLabel(v)
    end)

    slider:SetScript("OnValueChanged", function(self, value)
        setFn(value)
        RefreshLabel(value)
        ApplyBarLayout()
        UpdateBarVisuals()
    end)

    return slider
end

CreateCheckbox(settingsFrame, "Hide Bar", -42,
    function() return db and db.hidden end,
    function(v) if db then db.hidden = v end end)

CreateCheckbox(settingsFrame, "Lock Bar Position", -72,
    function() return db and db.locked end,
    function(v) if db then db.locked = v end end)

CreateCheckbox(settingsFrame, "Hide When Full Mana (When Locked)", -102,
    function() return db and db.hideWhenIdle end,
    function(v) if db then db.hideWhenIdle = v end end)

local orientLabel = settingsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
orientLabel:SetPoint("TOPLEFT", 26, -142)
orientLabel:SetText("Bar Orientation:")

local orientBtn = CreateFrame("Button", nil, settingsFrame, "GameMenuButtonTemplate")
orientBtn:SetPoint("LEFT", orientLabel, "RIGHT", 12, 0)
orientBtn:SetSize(130, 22)

local function SyncOrientationButton()
    local isVertical = db and (db.orientation == "VERTICAL")
    orientBtn:SetText(isVertical and "Vertical" or "Horizontal")
end

orientBtn:SetScript("OnShow", SyncOrientationButton)
orientBtn:SetScript("OnClick", function()
    if not db then return end
    db.orientation = (db.orientation == "VERTICAL") and "HORIZONTAL" or "VERTICAL"
    db.barWidth, db.barHeight = db.barHeight, db.barWidth
    SyncOrientationButton()
    ApplyBarLayout()
    UpdateBarVisuals()
end)

widthSlider = CreateSlider(settingsFrame, "Bar Width", 16, 360, 2, -186,
    function() return db and db.barWidth end,
    function(v) if db then db.barWidth = v end end)

heightSlider = CreateSlider(settingsFrame, "Bar Height", 16, 360, 2, -238,
    function() return db and db.barHeight end,
    function(v) if db then db.barHeight = v end end)

local resetBtn = CreateFrame("Button", nil, settingsFrame, "GameMenuButtonTemplate")
resetBtn:SetPoint("BOTTOMLEFT", 22, 16)
resetBtn:SetSize(140, 24)
resetBtn:SetText("Reset Position")
resetBtn:SetScript("OnClick", function()
    if not db then return end
    db.point = DEFAULTS.point
    db.relativePoint = DEFAULTS.relativePoint
    db.xOfs = DEFAULTS.xOfs
    db.yOfs = DEFAULTS.yOfs
    ApplyBarLayout()
    UpdateBarVisuals()
end)

local testBtn = CreateFrame("Button", nil, settingsFrame, "GameMenuButtonTemplate")
testBtn:SetPoint("BOTTOMRIGHT", -22, 16)
testBtn:SetSize(140, 24)
testBtn:SetText("Test 5s Timer")
testBtn:SetScript("OnClick", function()
    OnManaSpellCast(100)
    UpdateBarVisuals()
end)

-- ============================================================================
-- Events & Frame Loop
-- ============================================================================

local eventFrame = CreateFrame("Frame", ADDON_NAME .. "EventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("UNIT_POWER_FREQUENT")
eventFrame:RegisterEvent("UNIT_POWER_UPDATE")
eventFrame:RegisterEvent("UNIT_MAXPOWER")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        db = ForeverManaRegenAlertDB
        ApplyDefaults(db, DEFAULTS)
        RefreshRegenRates()
        SetStateFull()
        ApplyBarLayout()
        UpdateBarVisuals()
        PrintLog("Loaded. Type /fmr to open settings.")

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and arg1 == "player" then
        local spellID = (type(arg3) == "number" and arg3) or (type(arg2) == "number" and arg2) or nil
        local spendsMana, manaCost = GetSpellManaCost(spellID)
        if spendsMana then
            OnManaSpellCast(manaCost)
            UpdateBarVisuals()
        end

    elseif (event == "UNIT_POWER_FREQUENT" or event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER") and arg1 == "player" then
        if arg2 == "MANA" or arg2 == POWER_TYPE_MANA or arg2 == nil then
            SyncStateMachine()
            UpdateBarVisuals()
        end

    elseif event == "PLAYER_ENTERING_WORLD" then
        RefreshRegenRates()
        SetStateFull()
        UpdateBarVisuals()
    end
end)

eventFrame:SetScript("OnUpdate", function(self, elapsed)
    if not db or db.hidden then
        return
    end

    if stateMode == "FULL" then
        return
    end

    SyncStateMachine()
    UpdateBarVisuals()
end)

-- ============================================================================
-- Slash Commands
-- ============================================================================

SLASH_FOREVERMANAREGENALERT1 = "/fmr"
SLASH_FOREVERMANAREGENALERT2 = "/fmra"
SlashCmdList["FOREVERMANAREGENALERT"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "reset" then
        if db then
            db.point = DEFAULTS.point
            db.relativePoint = DEFAULTS.relativePoint
            db.xOfs = DEFAULTS.xOfs
            db.yOfs = DEFAULTS.yOfs
            ApplyBarLayout()
            UpdateBarVisuals()
        end
        PrintLog("Bar position reset.")
    elseif cmd == "test" then
        OnManaSpellCast(100)
        UpdateBarVisuals()
        PrintLog("Started 5-second test countdown.")
    else
        if settingsFrame:IsShown() then
            settingsFrame:Hide()
        else
            settingsFrame:Show()
        end
    end
end