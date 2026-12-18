-- ============================================================================
-- ForeverManaRegenAlert - Main addon initialization
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):NewAddon("ForeverManaRegenAlert", "AceConsole-3.0")

local SKLib = assert(_G.SKLib, "ForeverManaRegenAlert requires SKLib")

ForeverManaRegenAlert.name = "ForeverManaRegenAlert"
ForeverManaRegenAlert.SKLib = SKLib
ForeverManaRegenAlert.COLORS = SKLib.Theme.colors

ForeverManaRegenAlert.db = nil
ForeverManaRegenAlert.settingsFrame = nil

_G.FMR = ForeverManaRegenAlert
_G.ForeverManaRegenAlert = ForeverManaRegenAlert

-- ============================================================================
-- Addon Lifecycle
-- ============================================================================
function ForeverManaRegenAlert:OnInitialize()
    self.db = ForeverManaRegenAlertDB or {}
    ForeverManaRegenAlertDB = self.db
    self:ApplyDefaults(self.db, self.DEFAULTS)
end

-- ============================================================================
-- Module hooks (redefined in later files; safe forward declarations here)
-- ============================================================================
function ForeverManaRegenAlert:SyncOrientationButton() end
function ForeverManaRegenAlert:ApplyBarLayout() end
function ForeverManaRegenAlert:UpdateBarVisuals() end
function ForeverManaRegenAlert:ToggleSettings()
    if not self.settingsFrame then return end
    if self.settingsFrame:IsShown() then
        self.settingsFrame:Hide()
    else
        self.settingsFrame:Show()
    end
end
