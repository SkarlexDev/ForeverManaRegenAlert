-- ============================================================================
-- ForeverManaRegenAlert - Mana reading & power-pool detection
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local POWER_TYPE_MANA = FMR.POWER_TYPE_MANA

-- Safely extracts a plain, non-secret finite Lua number (or nil)
local function SafeNumber(val)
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
FMR.GetSafeNumber = SafeNumber

-- Reads current and max mana if exposed as non-secret numbers
function FMR:ReadManaValues()
    local cur, maxVal
    if C_Manifest and C_Manifest.GetMana then
        local ok, raw = pcall(C_Manifest.GetMana, "player")
        if ok then
            cur = SafeNumber(raw)
        end
    end
    if not cur and UnitPower then
        local ok, raw = pcall(UnitPower, "player", POWER_TYPE_MANA)
        if ok then
            cur = SafeNumber(raw)
        end
    end
    if UnitPowerMax then
        local ok, raw = pcall(UnitPowerMax, "player", POWER_TYPE_MANA)
        if ok then
            maxVal = SafeNumber(raw)
        end
    end
    return cur, maxVal
end

-- Returns whether the spell spends mana and, when known, its exact mana cost
function FMR:GetSpellManaCost(spellID)
    if not spellID then
        return false, 0
    end
    local getCostFn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if getCostFn then
        local ok, costs = pcall(getCostFn, spellID)
        if ok and type(costs) == "table" then
            for _, costInfo in ipairs(costs) do
                if costInfo and costInfo.type == POWER_TYPE_MANA then
                    local amt = SafeNumber(costInfo.cost) or SafeNumber(costInfo.minCost) or 0
                    if amt > 0 then
                        return true, amt
                    end
                end
            end
            return false, 0
        end
    end
    -- No cost API available: don't assume every cast spends mana.
    return false, 0
end

-- Returns true when the player's mana is (practically) full.
-- Prefers plain-readable UnitPower/UnitPowerMax, falls back to UnitPowerPercent.
function FMR:IsManaFull(cur, maxVal)
    if not cur or not maxVal then
        local rCur, rMax = self:ReadManaValues()
        cur = cur or rCur
        maxVal = maxVal or rMax
    end
    if cur and maxVal and maxVal > 0 then
        if cur >= maxVal then
            return true
        end
        -- Treat "practically full" as full so the last regen tick doesn't leave
        -- the bar stuck in FSR/REGEN for the remainder of the 5-second window.
        if (maxVal - cur) <= math.max(1, maxVal * 0.005) then
            return true
        end
    end
    if UnitPowerPercent then
        local ok, pct = pcall(UnitPowerPercent, "player", POWER_TYPE_MANA)
        pct = ok and SafeNumber(pct) or nil
        if pct and pct >= 100 then
            return true
        end
    end
    return false
end

-- Classes like Warrior, Rogue, Hunter, DK (Frost/Unholy), etc. have no mana
-- pool at all. The addon must never spin for them.
function FMR:HasManaPool()
    local cur, maxVal = self:ReadManaValues()
    if maxVal and maxVal > 0 then
        return true
    end
    if cur and cur > 0 then
        return true
    end
    -- Secondary check via power-type lookup (some clients hide the values until
    -- the unit is in the world); UnitPowerType returns the power enum.
    if UnitPowerType then
        local ok, powerType = pcall(UnitPowerType, "player")
        if ok and powerType ~= nil then
            if powerType == POWER_TYPE_MANA then
                return true
            end
            -- A concrete non-mana power type (RAGE=1, FOCUS=2, ENERGY=3, RUNIC=6)
            if powerType == 1 or powerType == 2 or powerType == 3 or powerType == 6 then
                return false
            end
        end
    end
    return false
end
