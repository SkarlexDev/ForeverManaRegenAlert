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
local ROW_HEIGHT = 52
local DUAL_ROW_HEIGHT = 44
local ROW_GAP = 8
local WINDOW_HEIGHT = 480
local HEADER_HEIGHT = 34
local FOOTER_HEIGHT = 40

local function CategoryRow(parent, yOffset, labelText)
    local row = SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = 24,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = COLORS.background,
        border = COLORS.border,
    })
    local label = SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
        "LEFT", row, "LEFT", 12, 0, COLORS.accent)
    label:SetJustifyH("LEFT")
    return row
end

local function ToggleRow(parent, yOffset, labelText, descriptionText, getFn, setFn)
    local row = SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = ROW_HEIGHT,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })
    local title = SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
        "TOPLEFT", row, "TOPLEFT", 12, -9, COLORS.text)
    title:SetJustifyH("LEFT")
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

local function InputRow(parent, yOffset, labelText, getFn, setFn, suffix)
    local row = SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = ROW_HEIGHT,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })
    local title = SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
        "TOPLEFT", row, "TOPLEFT", 12, -9, COLORS.text)
    title:SetJustifyH("LEFT")

    local input = CreateFrame("EditBox", nil, row, "BackdropTemplate")
    input:SetSize(100, 24)
    input:SetPoint("RIGHT", row, "RIGHT", -12, -14)
    input:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tileEdge = false,
        edgeSize = 1,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    input:SetBackdropColor(0.06, 0.06, 0.06, 0.95)
    input:SetBackdropBorderColor(0.35, 0.35, 0.35, 1)
    input:SetFontObject(GameFontHighlightSmall)
    input:SetTextInsets(6, 6, 2, 2)
    input:SetAutoFocus(false)
    input:SetMaxLetters(8)
    input:SetText(tostring(getFn() or ""))

    if suffix then
        local suf = SKLib.UI:CreateFont(row, suffix, "GameFontHighlightSmall",
            "RIGHT", input, "LEFT", -8, 0, COLORS.muted)
        suf:SetJustifyH("RIGHT")
    end

    local function commit()
        local text = (input:GetText() or ""):gsub("%s+", "")
        local num = tonumber(text)
        if not num or num <= 0 then
            input:SetText(tostring(getFn() or ""))
            return
        end
        setFn(num)
        FMR:ApplyBarLayout()
        FMR:UpdateBarVisuals()
        input:ClearFocus()
    end

    input:SetScript("OnEnterPressed", commit)
    input:SetScript("OnEditFocusLost", commit)
    input:SetScript("OnEscapePressed", function()
        input:SetText(tostring(getFn() or ""))
        input:ClearFocus()
    end)
    input:SetScript("OnEditFocusGained", function()
        input:HighlightText()
    end)

    return row,
        function()
            input:SetText(tostring(getFn() or ""))
            return true
        end
end

local function DualInputRow(parent, yOffset, label1, get1, set1, label2, get2, set2, suffix)
    local row = SKLib.UI:FrameBuilder({
        parent = parent,
        width = ROW_WIDTH,
        height = DUAL_ROW_HEIGHT,
        points = { { "TOPLEFT", parent, "TOPLEFT", PANEL_PADDING, yOffset } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })

    local innerPad = 10
    local gap = 10
    local pairGap = 6
    local inputW = 54
    local labelW = (ROW_WIDTH - innerPad * 2 - gap - inputW * 2 - pairGap * 2) / 2

    local function createInlinePair(labelText, anchorPoint, relFrame, relPoint, xOff, getFn)
        local lab = SKLib.UI:CreateFont(row, labelText, "GameFontNormal",
            "LEFT", relFrame, relPoint, xOff, 0, COLORS.text)
        lab:SetWidth(labelW)
        lab:SetJustifyH("LEFT")

        local box = CreateFrame("EditBox", nil, row, "BackdropTemplate")
        box:SetSize(inputW, 24)
        box:SetPoint("LEFT", lab, "RIGHT", pairGap, 0)
        box:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tileEdge = false,
            edgeSize = 1,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        box:SetBackdropColor(COLORS.background[1], COLORS.background[2], COLORS.background[3], 0.95)
        box:SetBackdropBorderColor(COLORS.border[1], COLORS.border[2], COLORS.border[3], 1)
        box:SetFontObject(GameFontHighlightSmall)
        box:SetTextInsets(5, 5, 2, 2)
        box:SetAutoFocus(false)
        box:SetMaxLetters(6)
        box:SetText(tostring(getFn() or ""))
        return lab, box
    end

    local _, input1 = createInlinePair(label1, "LEFT", row, "LEFT", innerPad, get1)
    local _, input2 = createInlinePair(label2, "LEFT", input1, "RIGHT", gap, get2)

    if suffix then
        local suf = SKLib.UI:CreateFont(row, suffix, "GameFontHighlightSmall",
            "RIGHT", input2, "LEFT", -6, 0, COLORS.muted)
        suf:SetJustifyH("RIGHT")
    end

    local function bindCommit(box, getFn, setFn)
        local function commit()
            local text = (box:GetText() or ""):gsub("%s+", "")
            local num = tonumber(text)
            if not num or num <= 0 then
                box:SetText(tostring(getFn() or ""))
                return
            end
            setFn(num)
            FMR:ApplyBarLayout()
            FMR:UpdateBarVisuals()
            box:ClearFocus()
        end

        box:SetScript("OnEnterPressed", commit)
        box:SetScript("OnEditFocusLost", commit)
        box:SetScript("OnEscapePressed", function()
            box:SetText(tostring(getFn() or ""))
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
    end

    bindCommit(input1, get1, set1)
    bindCommit(input2, get2, set2)

    return row,
        function()
            input1:SetText(tostring(get1() or ""))
            input2:SetText(tostring(get2() or ""))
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

    -- Tab buttons under the header
    local tabBar = SKLib.UI:FrameBuilder({
        parent = settingsFrame,
        width = PANEL_WIDTH - 2,
        height = 30,
        points = { { "TOPLEFT", settingsFrame, "TOPLEFT", 1, -(HEADER_HEIGHT + 8) } },
        background = COLORS.background,
        border = COLORS.border,
    })
    local function makeTab(text, pointRel)
        return SKLib.UI:ButtonBuilder({
            parent = tabBar,
            width = 100,
            height = 24,
            point = pointRel,
            text = text,
            background = COLORS.panel,
            hoverBackground = COLORS.panelHover,
            border = COLORS.border,
            hoverBorder = COLORS.accent,
        })
    end
    local tabGeneral = makeTab("General", { "LEFT", tabBar, "LEFT", 18, 0 })
    local tabBarCat = makeTab("Bar", { "LEFT", tabGeneral, "RIGHT", 8, 0 })

    -- Scrollable content body
    local scrollFrame = CreateFrame("ScrollFrame", ADDON_NAME .. "SettingsScroll", settingsFrame)
    scrollFrame:SetPoint("TOPLEFT", settingsFrame, "TOPLEFT", 1, -(HEADER_HEIGHT + 8 + 30))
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

    -- Category containers
    local generalContent = CreateFrame("Frame", nil, content)
    generalContent:SetSize(ROW_WIDTH, 1)
    generalContent:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    generalContent:Show()

    local barContent = CreateFrame("Frame", nil, content)
    barContent:SetSize(ROW_WIDTH, 1)
    barContent:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
    barContent:Hide()

    local function addToggleTo(parent, refY, labelText, descriptionText, getFn, setFn)
        local _, refresh = ToggleRow(parent, refY, labelText, descriptionText, getFn, setFn)
        return refresh, refY - ROW_HEIGHT - ROW_GAP
    end
    local function addInputTo(parent, refY, labelText, getFn, setFn, suffix)
        local _, refresh = InputRow(parent, refY, labelText, getFn, setFn, suffix)
        return refresh, refY - ROW_HEIGHT - ROW_GAP
    end
    local function addDualInputTo(parent, refY, label1, get1, set1, label2, get2, set2, suffix)
        local _, refresh = DualInputRow(parent, refY, label1, get1, set1, label2, get2, set2, suffix)
        return refresh, refY - DUAL_ROW_HEIGHT - ROW_GAP
    end

    -- General tab content
    local gy = -PANEL_PADDING
    local r1
    r1, gy = addToggleTo(generalContent, gy, "Show Bar", "Uncheck to fully hide the mana bar.",
        function() return FMR.db and FMR.db.hidden == false end,
        function(v) if FMR.db then FMR.db.hidden = not v end end)
    refreshers[#refreshers + 1] = r1

    local r2
    r2, gy = addToggleTo(generalContent, gy, "Lock Bar Position", "Prevents dragging the bar with the mouse.",
        function() return FMR.db and FMR.db.locked == true end,
        function(v) if FMR.db then FMR.db.locked = v end end)
    refreshers[#refreshers + 1] = r2

    local r3
    r3, gy = addToggleTo(generalContent, gy, "Hide When Full Mana", "Hides the bar while at 100% mana.",
        function() return FMR.db and FMR.db.hideWhenIdle == true end,
        function(v) if FMR.db then FMR.db.hideWhenIdle = v end end)
    refreshers[#refreshers + 1] = r3

    local r4
    r4, gy = addToggleTo(generalContent, gy, "Minimap Button", "Shows minimap button.",
        function() return FMR.db and FMR.db.showMinimapButton == true end,
        function(v)
            if FMR.db then FMR.db.showMinimapButton = v end
            FMR:UpdateMinimapButtonVisibility()
        end)
    refreshers[#refreshers + 1] = r4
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

    -- Bar tab content
    local by = -PANEL_PADDING
    local orientRow = SKLib.UI:FrameBuilder({
        parent = barContent,
        width = ROW_WIDTH,
        height = ROW_HEIGHT,
        points = { { "TOPLEFT", barContent, "TOPLEFT", PANEL_PADDING, by } },
        background = COLORS.panelRaised,
        border = COLORS.border,
    })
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

    local r5
    r5, by = addDualInputTo(barContent, by, "Width",
        function() return FMR.db and FMR.db.barWidth end,
        function(v) if FMR.db then FMR.db.barWidth = v end end,
        "Height",
        function() return FMR.db and FMR.db.barHeight end,
        function(v) if FMR.db then FMR.db.barHeight = v end end)
    refreshers[#refreshers + 1] = r5
    barContent:SetHeight(math.abs(by) + PANEL_PADDING + 20)

    -- Tab switching
    local function showTab(name)
        if name == "General" then
            generalContent:Show()
            barContent:Hide()
            tabGeneral:SetBackdropColor(unpack(COLORS.panelHover))
            tabBarCat:SetBackdropColor(unpack(COLORS.panel))
            content:SetHeight(generalContent:GetHeight() + PANEL_PADDING)
        else
            generalContent:Hide()
            barContent:Show()
            tabGeneral:SetBackdropColor(unpack(COLORS.panel))
            tabBarCat:SetBackdropColor(unpack(COLORS.panelHover))
            content:SetHeight(barContent:GetHeight() + PANEL_PADDING)
        end
        scrollFrame:UpdateScrollChildRect()
        scrollbar:Update()
    end
    tabGeneral:SetScript("OnClick", function() showTab("General") end)
    tabBarCat:SetScript("OnClick", function() showTab("Bar") end)
    showTab("General")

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