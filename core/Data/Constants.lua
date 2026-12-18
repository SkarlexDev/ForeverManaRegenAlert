-- ============================================================================
-- ForeverManaRegenAlert - Shared constants & defaults
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert

FMR.ADDON_NAME = "ForeverManaRegenAlert"
FMR.MINIMAP_ICON_NAME = "ForeverManaRegenAlert"
FMR.MINIMAP_ICON_TEXTURE = "Interface\\AddOns\\ForeverManaRegenAlert\\core\\Media\\Textures\\Logo"

FMR.FSR_DURATION = 5.0
FMR.POWER_TYPE_MANA = 0
FMR.REGEN_TICK_INTERVAL = 2.0

FMR.DEFAULTS = {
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
    showMinimapButton = true,
    hide = false, -- LibDBIcon saved state (true = minimap icon hidden)
}

ForeverManaRegenAlertDB = ForeverManaRegenAlertDB or {}
