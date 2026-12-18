-- ============================================================================
-- ForeverManaRegenAlert - Shared helpers
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert

function FMR:PrintLog(msg)
    print("|cff5cc8ff" .. self.ADDON_NAME .. "|r: " .. msg)
end

function FMR:ApplyDefaults(tbl, defaults)
    for k, v in pairs(defaults) do
        if tbl[k] == nil then
            tbl[k] = v
        end
    end
end
