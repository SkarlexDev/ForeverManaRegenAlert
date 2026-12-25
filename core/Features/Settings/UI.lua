-- ============================================================================
-- ForeverManaRegenAlert - SKLib-styled Settings Window (/fmr)
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local SKLib = FMR.SKLib
local COLORS = FMR.COLORS
local ADDON_NAME = FMR.ADDON_NAME
local DEFAULTS = FMR.DEFAULTS

local unpack = unpack or table.unpack

local PANEL_WIDTH = 380
local PANEL_PADDING = 16
local SCROLLBAR_WIDTH = 8
local SCROLLBAR_OFFSET = 4
local SCROLLBAR_RIGHT_MARGIN = 10
local ROW_WIDTH = PANEL_WIDTH - PANEL_PADDING * 2 - SCROLLBAR_OFFSET - SCROLLBAR_WIDTH - 2
local ROW_HEIGHT = 52
local DUAL_ROW_HEIGHT = 44
local ROW_GAP = 8
local WINDOW_HEIGHT = 480
local HEADER_HEIGHT = 34
local TAB_BAR_HEIGHT = 30
local FOOTER_HEIGHT = 40

local BACKDROP_1PX = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tileEdge = false,
    edgeSize = 1,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
}

local function CreateStyledEditBox(parent, width, height, maxLetters, padX, bgColor, borderColor)
    local box = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
    box:SetSize(width, height)
    box:SetBackdrop(BACKDROP_1PX)
    box:SetBackdropColor(bgColor[1], bgColor[2], bgColor[3], 0.95)
    box:SetBackdropBorderColor(borderColor[1], borderColor[2], borderColor[3], 1)
    box:SetFontObject(GameFontHighlightSmall)
    box:SetTextInsets(padX, padX, 2, 2)
    box:SetAutoFocus(false)
    box:SetMaxLetters(maxLetters)
    return box
end

local function BindNumericCommit(box, getFn, setFn, onCommit)
    local function resetText()
        box:SetText(tostring(getFn() or ""))
    end

    local function commit()
        local text = (box:GetText() or ""):gsub("%s+", "")
        local num = tonumber(text)
        if not num or num <= 0 then
            resetText()
            return
        end
        setFn(num)
        if onCommit then
            onCommit(num)
        else
            FMR:ApplyBarLayout()
            FMR:UpdateBarVisuals()
        end
        box:ClearFocus()
    end

    box:SetScript("OnEnterPressed", commit)
    box:SetScript("OnEditFocusLost", commit)
    box:SetScript("OnEscapePressed", function()
        resetText()
        box:ClearFocus()
    end)
    box:SetScript("OnEditFocusGained", function()
        box:HighlightText()
    end)
    box:SetScript("OnEnter", function()
        box:SetBackdropBorderColor(unpack(COLORS.accent))
    end)
    box:SetScript("OnLeave", function()
        box:SetBackdropBorderColor(COLORS.border[1], COLORS.border[2], COLORS.border[3], 1)
    end)

    return resetText
end

local function CreateRowFrame(parent, yOffset, height, background)
    return SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = height,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = background or COLORS.panelRaised,
        border = COLORS.border,
    })
end

local function ToggleRow(parent, yOffset, labelText, descriptionText, getFn, setFn)
    local row = CreateRowFrame(parent, yOffset, ROW_HEIGHT)

    local title = SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
        "TOPLEFT", row, "TOPLEFT", 12, -9, COLORS.text)
    title:SetJustifyH("LEFT")

    local description = SKLib.UI:CreateFont(row, descriptionText, "GameFontHighlightSmall",
        "TOPLEFT", row, "TOPLEFT", 12, -28, COLORS.muted)
    description:SetWidth(ROW_WIDTH - 74)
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

local function DualInputRow(parent, yOffset, label1, get1, set1, label2, get2, set2, suffix)
    local row = CreateRowFrame(parent, yOffset, DUAL_ROW_HEIGHT)

    local innerPad = 10
    local gap = 8
    local pairGap = 4
    local suffixReserve = suffix and 26 or 0
    local inputW = 46
    local usableW = ROW_WIDTH - innerPad * 2 - gap - inputW * 2 - pairGap * 2 - suffixReserve
    local labelW = math.max(36, math.floor(usableW / 2))

    local function createInlinePair(labelText, relFrame, relPoint, xOff, getFn)
        local lab = SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
            "LEFT", relFrame, relPoint, xOff, 0, COLORS.text)
        lab:SetWidth(labelW)
        lab:SetJustifyH("LEFT")

        local box = CreateStyledEditBox(row, inputW, 24, 6, 4, COLORS.background, COLORS.border)
        box:SetPoint("LEFT", lab, "RIGHT", pairGap, 0)
        box:SetText(tostring(getFn() or ""))
        return lab, box
    end

    local _, input1 = createInlinePair(label1, row, "LEFT", innerPad, get1)
    local _, input2 = createInlinePair(label2, input1, "RIGHT", gap, get2)

    if suffix then
        local suf = SKLib.UI:CreateFont(row, suffix, "GameFontHighlightSmall",
            "LEFT", input2, "RIGHT", 4, 0, COLORS.muted)
        suf:SetJustifyH("LEFT")
    end

    local reset1 = BindNumericCommit(input1, get1, set1)
    local reset2 = BindNumericCommit(input2, get2, set2)

    return row, function()
        reset1()
        reset2()
        return true
    end
end

local function CreateTabContent(parent, scrollChild)
    local frame = CreateFrame("Frame", nil, scrollChild)
    frame:SetSize(ROW_WIDTH, 1)
    frame:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, 0)
    frame:Hide()
    return frame
end

function FMR:InitSettings()
    if self.settingsFrame then return end

    local frameName = ADDON_NAME .. "SettingsFrame"
    local settingsFrame = SKLib.UI:FrameBuilder({
        frameName = frameName,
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
    table.insert(UISpecialFrames, frameName)

    -- Header (drag handle)
    local header = SKLib.UI:FrameBuilder({
        parent = settingsFrame,
        width = PANEL_WIDTH - 2,
        height = HEADER_HEIGHT,
        points = { { "TOP", settingsFrame, "TOP", 0, -1 } },
        background = COLORS.panel,
        border = COLORS.border,
    })
    local headerTitle = SKLib.UI:CreateFont(header, "Forever Mana Regen Alert", "GameFontNormal",
        "LEFT", header, "LEFT", 14, 0, COLORS.text)
    headerTitle:SetJustifyH("LEFT")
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

    local refreshers = {}

    -- Tab bar
    local tabBar = SKLib.UI:FrameBuilder({
        parent = settingsFrame,
        width = PANEL_WIDTH - 2,
        height = TAB_BAR_HEIGHT,
        points = { { "TOPLEFT", settingsFrame, "TOPLEFT", 1, -(HEADER_HEIGHT + 8) } },
        background = COLORS.background,
        border = COLORS.border,
    })
    local function makeTab(text, pointRel)
        return SKLib.UI:ButtonBuilder({
            parent = tabBar,
            width = 104,
            height = 24,
            point = pointRel,
            text = text,
            background = COLORS.panel,
            hoverBackground = COLORS.panelHover,
            border = COLORS.border,
            hoverBorder = COLORS.accent,
        })
    end
    local tabGeneral = makeTab("General", { "LEFT", tabBar, "LEFT", 16, 0 })
    local tabBarCat = makeTab("Bar", { "LEFT", tabGeneral, "RIGHT", 8, 0 })
    local tabTheme = makeTab("Theme", { "LEFT", tabBarCat, "RIGHT", 8, 0 })

    -- Scrollable body
    local scrollFrame = CreateFrame("ScrollFrame", ADDON_NAME .. "SettingsScroll", settingsFrame)
    scrollFrame:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 1, -(HEADER_HEIGHT + 8 + TAB_BAR_HEIGHT))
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

    local generalContent = CreateTabContent(settingsFrame, content)
    local barContent = CreateTabContent(settingsFrame, content)
    local themeContent = CreateTabContent(settingsFrame, content)

    local function addToggleTo(parent, refY, labelText, descriptionText, getFn, setFn)
        local _, refresh = ToggleRow(parent, refY, labelText, descriptionText, getFn, setFn)
        refreshers[#refreshers + 1] = refresh
        return refY - ROW_HEIGHT - ROW_GAP
    end

    local function addDualInputTo(parent, refY, label1, get1, set1, label2, get2, set2, suffix)
        local _, refresh = DualInputRow(parent, refY, label1, get1, set1, label2, get2, set2, suffix)
        refreshers[#refreshers + 1] = refresh
        return refY - DUAL_ROW_HEIGHT - ROW_GAP
    end

    -- General tab
    local gy = -PANEL_PADDING
    gy = addToggleTo(generalContent, gy, "Show Bar", "Uncheck to fully hide the mana bar.",
        function() return FMR.db and FMR.db.hidden == false end,
        function(v) if FMR.db then FMR.db.hidden = not v end end)
    gy = addToggleTo(generalContent, gy, "Lock Bar Position", "Prevents dragging the bar with the mouse.",
        function() return FMR.db and FMR.db.locked == true end,
        function(v) if FMR.db then FMR.db.locked = v end end)
    gy = addToggleTo(generalContent, gy, "Hide When Full Mana", "Hides the bar while at 100% mana.",
        function() return FMR.db and FMR.db.hideWhenIdle == true end,
        function(v) if FMR.db then FMR.db.hideWhenIdle = v end end)
    gy = addToggleTo(generalContent, gy, "Minimap Button", "Shows minimap button.",
        function() return FMR.db and FMR.db.showMinimapButton == true end,
        function(v)
            if FMR.db then FMR.db.showMinimapButton = v end
            FMR:UpdateMinimapButtonVisibility()
        end)
    gy = gy - 8

    local supportAnchor = CreateFrame("Frame", nil, generalContent)
    supportAnchor:SetSize(1, 1)
    supportAnchor:SetPoint("TOPLEFT", generalContent, "TOPLEFT", PANEL_PADDING, gy - 2)
    SKLib.Support:CreateSection({
        parent = generalContent,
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
    generalContent:SetHeight(math.abs(gy) + PANEL_PADDING + 50)

    -- Bar tab
    local by = -PANEL_PADDING
    local orientRow = CreateRowFrame(barContent, by, ROW_HEIGHT)
    local orientLabel = SKLib.UI:CreateFont(orientRow, "Bar Orientation", "GameFontNormal",
        "LEFT", orientRow, "LEFT", 12, 0, COLORS.text)
    orientLabel:SetJustifyH("LEFT")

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
    by = by - ROW_HEIGHT - ROW_GAP

    by = addDualInputTo(barContent, by, "Width",
        function() return FMR.db and FMR.db.barWidth end,
        function(v) if FMR.db then FMR.db.barWidth = v end end,
        "Height",
        function() return FMR.db and FMR.db.barHeight end,
        function(v) if FMR.db then FMR.db.barHeight = v end end)
    barContent:SetHeight(math.abs(by) + PANEL_PADDING + 20)

    -- Theme tab
    local themeCardHeight = 108
    local themeCard = CreateRowFrame(themeContent, -PANEL_PADDING, themeCardHeight)
    local themeTitle = SKLib.UI:CreateFont(themeCard, "Appearance & Presets", "GameFontNormal",
        "TOPLEFT", themeCard, "TOPLEFT", 12, -10, COLORS.text)
    themeTitle:SetJustifyH("LEFT")
    local themeDesc = SKLib.UI:CreateFont(themeCard, "Open Theme Studio to customize colors and live UI styling.",
        "GameFontHighlightSmall", "TOPLEFT", themeCard, "TOPLEFT", 12, -28, COLORS.muted)
    themeDesc:SetWidth(ROW_WIDTH - 24)
    themeDesc:SetJustifyH("LEFT")
    themeDesc:SetWordWrap(true)

    SKLib.UI:ButtonBuilder({
        parent = themeCard,
        width = 140,
        height = 28,
        point = { "BOTTOMLEFT", themeCard, "BOTTOMLEFT", 12, 12 },
        text = "Theme Studio",
        fontTemplate = "GameFontNormalSmall",
        background = COLORS.background,
        hoverBackground = COLORS.panelHover,
        border = COLORS.border,
        hoverBorder = COLORS.accent,
        onClickScript = function()
            if _G.SKLib and _G.SKLib.ThemeStudio then
                _G.SKLib.ThemeStudio:Toggle()
            end
        end,
    })
    themeContent:SetHeight(themeCardHeight + PANEL_PADDING * 2)

    -- Tab switching
    local tabs = {
        General = { button = tabGeneral, frame = generalContent },
        Bar     = { button = tabBarCat,  frame = barContent },
        Theme   = { button = tabTheme,   frame = themeContent },
    }

    local function showTab(name)
        for tabName, tab in pairs(tabs) do
            local active = (tabName == name)
            if active then
                tab.frame:Show()
            else
                tab.frame:Hide()
            end
            tab.button:SetBackdropColor(unpack(active and COLORS.panelHover or COLORS.panel))
        end
        content:SetHeight(tabs[name].frame:GetHeight() + PANEL_PADDING)
        scrollFrame:SetVerticalScroll(0)
        scrollFrame:UpdateScrollChildRect()
        scrollbar:Update()
    end

    tabGeneral:SetScript("OnClick", function() showTab("General") end)
    tabBarCat:SetScript("OnClick", function() showTab("Bar") end)
    tabTheme:SetScript("OnClick", function() showTab("Theme") end)
    showTab("General")

    -- Footer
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
            FMR:UpdateTestButtonLabel()
            FMR:UpdateBarVisuals()
        end,
    })
    FMR.testButtonLabel = testButton and testButton.label or nil

    function FMR:UpdateTestButtonLabel()
        if self.testButtonLabel then
            self.testButtonLabel:SetText(self:IsTestActive() and "Stop Test Timer" or "Test 5s Timer")
        end
    end

    refreshers[#refreshers + 1] = function()
        FMR:UpdateTestButtonLabel()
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