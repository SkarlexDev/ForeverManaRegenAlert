-- ============================================================================
-- ForeverManaRegenAlert - Bootstrap / Entry Point
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert

-- ============================================================================
-- Entry point: Initializes all modules
-- ============================================================================
function FMR:Init()
    self:InitSavedVariables()
    self:InitBar()
    self:SetStateFull()
    self:InitSettings()
    self:InitMinimapButton()
    self:SyncStateMachine()
    self:ApplyBarLayout()
    self:UpdateBarVisuals()
    self:RefreshRegenRates()
    self:PrintLog("Loaded. Type /fmr to open settings.")
end