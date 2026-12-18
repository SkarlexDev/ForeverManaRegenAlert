-- ============================================================================
-- ForeverManaRegenAlert - SKLib-styled Settings Window (/fmr)
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local SKLib = FMR.SKLib
local COLORS = FMR.COLORS
local ADDON_NAME = FMR.ADDON_NAME
local DEFAULTS = FMR.DEFAULTS

local PANEL_WIDTH = 380
local PANEL_PADDING = 16
local SCROLLBAR_WIDTH = 8
local SCROLLBAR_OFFSET = 4
local SCROLLBAR_RIGHT_MARGIN = 10
local ROW_WIDTH = PANEL_WIDTH - PANEL_PADDING * 2 - SCROLLBAR_OFFSET - SCROLLBAR_WIDTH - 2
local ROW_HEIGHT = 54
local ROW_GAP = 8
local WINDOW_HEIGHT = 470
local HEADER_HEIGHT = 34
local FOOTER_HEIGHT = 40

local function ToggleRow(parent, yOffset, labelText, descriptionText, getFn, setFn)
    local row = SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = ROW_HEIGHT,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })
    SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
        "TOPLEFT", row, "TOPLEFT", 12, -9, COLORS.text)
    local description = SKLib.UI:CreateFont(row, descriptionText, "GameFontHighlightSmall",
        "TOPLEFT", row, "TOPLEFT", 12, -28, COLORS.muted)
    description:SetWidth(ROW_WIDTH - 12 - 38 - 24)
    description:SetJustifyH("LEFT")
    description:SetWordWrap(true)

    local _, refresh = SKLib.UI:ToggleBuilder({
        parent = row,
        width = 38,
        height = 20,
        point = { "RIGHT", row, "RIGHT", -12, 0 },
        switchWidth = 38,
        switchRightInset = 0,
        label = "",
        labelRightPadding = 0,
        getValue = getFn,
        onValueChanged = function(enabled)
            setFn(enabled)
            FMR:SyncStateMachine()
            FMR:ApplyBarLayout()
            FMR:UpdateBarVisuals()
        end,
    })
    return row, refresh
end

local function SliderRow(parent, yOffset, labelText, getFn, setFn)
    local row = SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = ROW_HEIGHT,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })
    SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
        "TOPLEFT", row, "TOPLEFT", 12, -9, COLORS.text)

    -- Create a standard WoW slider using OptionsSliderTemplate
    local slider = CreateFrame("Slider", nil, row, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", row, "TOPLEFT", 12, -24)
    slider:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -30, 8)
    slider:SetMinMaxValues(16, 360)
    slider:SetValueStep(2)

    -- Create our own low/high value texts since the slider may not have them automatically
    local lowText = slider:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    lowText:SetPoint("BOTTOMLEFT", slider, "BOTTOMLEFT", 0, 2)
    lowText:SetText("16")

    local highText = slider:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    highText:SetPoint("BOTTOMRIGHT", slider, "BOTTOMRIGHT", 0, 2)
    highText:SetText("360")

    -- Font string to display the current value
    local valueText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    valueText:SetPoint("CENTER", slider, "CENTER", 0, 0)

    -- Initial value
    local initialValue = getFn()
    slider:SetValue(initialValue)
    valueText:SetText(string.format("%d px", initialValue))

    -- Slider OnValueChanged script
    slider:SetScript("OnValueChanged", function(self, value, ...)
        setFn(value)
        FMR:ApplyBarLayout()
        FMR:UpdateBarVisuals()
        valueText:SetText(string.format("%d px", value))
    end)

    return row,
        function()
            -- refresh function: update the displayed value
            local v = getFn()
            valueText:SetText(string.format("%d px", v))
            return true
        end
end

function FMR:InitSettings()
    if self.settingsFrame then return end

    local settingsFrame = SKLib.UI:FrameBuilder({
        frameName = ADDON_NAME .. "SettingsFrame",
        parent = UIParent,
        width = PANEL_WIDTH,
        height = WINDOW_HEIGHT,
        point = "CENTER",
        background = COLORS.background,
        border = COLORS.border,
    })
    self.settingsFrame = settingsFrame
    settingsFrame:SetMovable(true)
    settingsFrame:EnableMouse(true)
    settingsFrame:SetFrameStrata("DIALOG")
    settingsFrame:RegisterForDrag("LeftButton")
    settingsFrame:SetScript("OnDragStart", settingsFrame.StartMoving)
    settingsFrame:SetScript("OnDragStop", settingsFrame.StopMovingOrSizing)
    table.insert(UISpecialFrames, ADDON_NAME .. "SettingsFrame")

    -- Title bar (also the drag handle)
    local header = SKLib.UI:FrameBuilder({
        parent = settingsFrame,
        width = PANEL_WIDTH - 2,
        height = HEADER_HEIGHT,
        points = { { "TOP", settingsFrame, "TOP", 0, -1 } },
        background = COLORS.panel,
        border = COLORS.border,
    })
    SKLib.UI:CreateFont(header, "Forever Mana Regen Alert", "GameFontNormal",
        "LEFT", header, "LEFT", 14, 0, COLORS.text)
    SKLib.UI:ButtonBuilder({
        parent = header,
        width = 24,
        height = 20,
        point = { "RIGHT", header, "RIGHT", -6, 0 },
        text = "X",
        background = COLORS.panel,
        hoverBackground = COLORS.panelHover,
        hoverBorder = COLORS.accent,
        onClickScript = function() settingsFrame:Hide() end,
    })

    -- Scrollable content body: keep the scrollbar INSIDE the window, clear of the right edge.
    -- (ScrollbarBuilder pins itself at scrollFrame's RIGHT edge + offset.)
    local scrollFrame = CreateFrame("ScrollFrame", ADDON_NAME .. "SettingsScroll", settingsFrame)
    scrollFrame:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 1, -(HEADER_HEIGHT + 8))
    scrollFrame:SetPoint("BOTTOMRIGHT", settingsFrame, "BOTTOMRIGHT",
        -(SCROLLBAR_OFFSET + SCROLLBAR_WIDTH + SCROLLBAR_RIGHT_MARGIN + 1), FOOTER_HEIGHT + 8)
    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(ROW_WIDTH, 1)
    scrollFrame:SetScrollChild(content)
    local scrollbar = SKLib.UI:ScrollbarBuilder({
        scrollFrame = scrollFrame,
        parent = settingsFrame,
        width = SCROLLBAR_WIDTH,
        offset = SCROLLBAR_OFFSET,
        trackColor = COLORS.border,
        trackAlpha = 0.18,
        thumbColor = COLORS.accentSoft,
        thumbHoverColor = COLORS.accent,
        thumbAlpha = 0.35,
        thumbHoverAlpha = 0.85,
    })
    settingsFrame.scrollbar = scrollbar

    local y = -PANEL_PADDING
    local refreshers = {}
    local function addToggle(labelText, descriptionText, getFn, setFn)
        local row, refresh = ToggleRow(content, y, labelText, descriptionText, getFn, setFn)
        y = y - ROW_HEIGHT - ROW_GAP
        refreshers[#refreshers + 1] = refresh
        return row, refresh
    end
    local function addSlider(labelText, getFn, setFn)
        local row, refresh = SliderRow(content, y, labelText, getFn, setFn)
        y = y - ROW_HEIGHT - ROW_GAP
        refreshers[#refreshers + 1] = refresh
        return row, refresh
    end

    addToggle("Show Bar", "Uncheck to fully hide the mana bar.",
        function() return FMR.db and FMR.db.hidden == false end,
        function(v) if FMR.db then FMR.db.hidden = not v end end)
    addToggle("Lock Bar Position", "Prevents dragging the bar with the mouse.",
        function() return FMR.db and FMR.db.locked == true end,
        function(v) if FMR.db then FMR.db.locked = v end end)
    addToggle("Hide When Full Mana", "Hides the bar while at 100% mana.",
        function() return FMR.db and FMR.db.hideWhenIdle == true end,
        function(v) if FMR.db then FMR.db.hideWhenIdle = v end end)
    addToggle("Minimap Button", "Shows the Forever Mana Regen Alert launcher near your minimap.",
        function() return FMR.db and FMR.db.showMinimapButton == true end,
        function(v)
            if FMR.db then FMR.db.showMinimapButton = v end
            FMR:UpdateMinimapButtonVisibility()
        end)

    -- Orientation row
    local orientRow = SKLib.UI:FrameBuilder({
        parent = content,
        width = ROW_WIDTH,
        height = ROW_HEIGHT,
        points = { { "TOPLEFT", content, "TOPLEFT", PANEL_PADDING, y } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })
    SKLib.UI:CreateFont(orientRow, "Bar Orientation", "GameFontNormal",
        "LEFT", orientRow, "LEFT", 12, 0, COLORS.text)
    local orientButton = SKLib.UI:ButtonBuilder({
        parent = orientRow,
        width = 110,
        height = 24,
        point = { "RIGHT", orientRow, "RIGHT", -12, 0 },
        text = "Horizontal",
        background = COLORS.background,
        hoverBackground = COLORS.panelHover,
        border = COLORS.border,
        hoverBorder = COLORS.accent,
        onClickScript = function()
            local db = FMR.db
            if not db then return end
            db.orientation = (db.orientation == "VERTICAL") and "HORIZONTAL" or "VERTICAL"
            db.barWidth, db.barHeight = db.barHeight, db.barWidth
            FMR:SyncOrientationButton()
            FMR:ApplyBarLayout()
            FMR:UpdateBarVisuals()
        end,
    })
    function FMR:SyncOrientationButton()
        local isVertical = self.db and (self.db.orientation == "VERTICAL")
        if orientButton and orientButton.label then
            orientButton.label:SetText(isVertical and "Vertical" or "Horizontal")
        end
    end
    refreshers[#refreshers + 1] = function() FMR:SyncOrientationButton() end
    y = y - ROW_HEIGHT - ROW_GAP

    addSlider("Bar Width",
        function() return FMR.db and FMR.db.barWidth end,
        function(v) if FMR.db then FMR.db.barWidth = v end end)
    addSlider("Bar Height",
        function() return FMR.db and FMR.db.barHeight end,
        function(v) if FMR.db then FMR.db.barHeight = v end end)

    -- Support / Discord row (shared SKLib.Support)
    local supportAnchor = CreateFrame("Frame", nil, content)
    supportAnchor:SetSize(1, 1)
    supportAnchor:SetPoint("TOPLEFT", content, "TOPLEFT", PANEL_PADDING, y - 2)
    SKLib.Support:CreateSection({
        parent = content,
        anchor = supportAnchor,
        addonTitle = "Forever Mana Regen Alert",
        dialogID = "FOREVERMANAREGENALERT_DISCORD_INVITE",
        heading = "Support",
        description = "Need help, found an issue, or want to share feedback? Join the community on Discord.",
        headingColor = COLORS.accent,
        descriptionColor = COLORS.muted,
        width = ROW_WIDTH - 24,
        buttonWidth = 150,
        buttonHeight = 26,
        gap = 0,
    })
    y = y - ROW_HEIGHT - 8

    content:SetHeight(math.abs(y) + PANEL_PADDING)
    scrollFrame:UpdateScrollChildRect()
    scrollbar:Update()

    -- Footer buttons
    local footer = SKLib.UI:FrameBuilder({
        parent = settingsFrame,
        width = PANEL_WIDTH - 2,
        height = FOOTER_HEIGHT,
        points = { { "BOTTOM", settingsFrame, "BOTTOM", 0, 1 } },
        background = COLORS.panel,
        border = COLORS.border,
    })
    SKLib.UI:ButtonBuilder({
        parent = footer,
        width = 140,
        height = 24,
        point = { "LEFT", footer, "LEFT", 12, 0 },
        text = "Reset Position",
        background = COLORS.background,
        hoverBackground = COLORS.panelHover,
        border = COLORS.border,
        hoverBorder = COLORS.accent,
        onClickScript = function()
            local db = FMR.db
            if not db then return end
            db.point = DEFAULTS.point
            db.relativePoint = DEFAULTS.relativePoint
            db.xOfs = DEFAULTS.xOfs
            db.yOfs = DEFAULTS.yOfs
            FMR:ApplyBarLayout()
            FMR:UpdateBarVisuals()
        end,
    })
    local testButton = SKLib.UI:ButtonBuilder({
        parent = footer,
        width = 140,
        height = 24,
        point = { "RIGHT", footer, "RIGHT", -12, 0 },
        text = "Test 5s Timer",
        background = COLORS.background,
        hoverBackground = COLORS.panelHover,
        border = COLORS.border,
        hoverBorder = COLORS.accent,
        onClickScript = function()
            FMR:ToggleTestTimer()
            if FMR.testButtonLabel then
                FMR.testButtonLabel:SetText(FMR:IsTestActive() and "Stop Test Timer" or "Test 5s Timer")
            end
            FMR:UpdateBarVisuals()
        end,
    })
    FMR.testButtonLabel = testButton and testButton.label or nil
    refreshers[#refreshers + 1] = function()
        if FMR.testButtonLabel then
            FMR.testButtonLabel:SetText(FMR:IsTestActive() and "Stop Test Timer" or "Test 5s Timer")
        end
    end

    settingsFrame.Refresh = function()
        for _, refresh in ipairs(refreshers) do refresh() end
    end
    settingsFrame:SetScript("OnShow", function()
        if settingsFrame.Refresh then settingsFrame.Refresh() end
        scrollFrame:UpdateScrollChildRect()
        scrollbar:Update()
    end)
    settingsFrame:Hide()
end
