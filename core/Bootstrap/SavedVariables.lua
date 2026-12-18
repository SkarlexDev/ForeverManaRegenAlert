local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local DEFAULTS = FMR.DEFAULTS

-- ============================================================================
-- Saved Variables Initialization
-- ============================================================================

function FMR:InitSavedVariables()
    self.db = ForeverManaRegenAlertDB or {}
    ForeverManaRegenAlertDB = self.db
    self:ApplyDefaults(self.db, self.DEFAULTS)
end