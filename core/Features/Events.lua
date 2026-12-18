-- ============================================================================
-- ForeverManaRegenAlert - Events, frame loop & slash commands
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local ADDON_NAME = FMR.ADDON_NAME
local POWER_TYPE_MANA = FMR.POWER_TYPE_MANA

local eventFrame = CreateFrame("Frame", ADDON_NAME .. "EventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
eventFrame:RegisterEvent("UNIT_POWER_FREQUENT")
eventFrame:RegisterEvent("UNIT_POWER_UPDATE")
eventFrame:RegisterEvent("UNIT_MAXPOWER")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        FMR:Init()

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and arg1 == "player" then
        local spellID = (type(arg3) == "number" and arg3) or (type(arg2) == "number" and arg2) or nil
        local spendsMana, manaCost = FMR:GetSpellManaCost(spellID)
        if spendsMana then
            FMR:OnManaSpellCast(manaCost)
            FMR:UpdateBarVisuals()
        end

    elseif (event == "UNIT_POWER_FREQUENT" or event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER") and arg1 == "player" then
        if arg2 == "MANA" or arg2 == POWER_TYPE_MANA or arg2 == nil then
            FMR:SyncStateMachine()
            FMR:UpdateBarVisuals()
        end

    elseif event == "PLAYER_ENTERING_WORLD" then
        FMR:RefreshRegenRates()
        FMR:SyncStateMachine()
        FMR:UpdateBarVisuals()
    end
end)

local poolCheckElapsed = 0
local POOL_CHECK_INTERVAL = 0.5

eventFrame:SetScript("OnUpdate", function(self, elapsed)
    local db = FMR.db
    if not db or db.hidden then
        return
    end

    -- Non-mana classes (warrior, rogue, hunter, etc.): stay idle.
    -- Group queries so we don't call UnitPower every frame.
    poolCheckElapsed = poolCheckElapsed + (elapsed or 0)
    if poolCheckElapsed >= POOL_CHECK_INTERVAL or FMR.stateMode ~= "FULL" then
        poolCheckElapsed = 0
        if not FMR:HasManaPool() then
            if FMR.stateMode ~= "FULL" then
                FMR:SetStateFull()
                FMR:UpdateBarVisuals()
            end
            return
        end
    end

    if FMR.stateMode == "FULL" then
        -- Still sync cheaply while full so a real cast / lost mana flips the state.
        FMR:SyncStateMachine()
        if FMR.stateMode == "FULL" then
            return
        end
    end

    FMR:SyncStateMachine()
    FMR:UpdateRegenMeasure()
    FMR:UpdateBarVisuals()
end)

-- ============================================================================
-- Slash Commands
-- ============================================================================

SLASH_FOREVERMANAREGENALERT1 = "/fmr"
SLASH_FOREVERMANAREGENALERT2 = "/fmra"
SlashCmdList["FOREVERMANAREGENALERT"] = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "reset" then
        if FMR.db then
            FMR.db.point = FMR.DEFAULTS.point
            FMR.db.relativePoint = FMR.DEFAULTS.relativePoint
            FMR.db.xOfs = FMR.DEFAULTS.xOfs
            FMR.db.yOfs = FMR.DEFAULTS.yOfs
            FMR:ApplyBarLayout()
            FMR:UpdateBarVisuals()
        end
        FMR:PrintLog("Bar position reset.")
    elseif cmd == "test" then
        local wasActive = FMR:IsTestActive()
        FMR:ToggleTestTimer()
        FMR:UpdateBarVisuals()
        if FMR:IsTestActive() then
            FMR:PrintLog("Started 5-second test countdown.")
        elseif wasActive then
            FMR:PrintLog("Stopped test countdown.")
        else
            FMR:PrintLog("Test countdown unavailable (no mana pool).")
        end
    else
        FMR:ToggleSettings()
    end
end
