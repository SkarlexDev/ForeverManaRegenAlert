-- ============================================================================
-- ForeverManaRegenAlert - Mana regeneration rate estimates
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local REGEN_TICK_INTERVAL = FMR.REGEN_TICK_INTERVAL

-- Base mana regenerated per spirit point per second for each player level
-- (levels 1-60 only; WoW: Forever / Classic cap is 60).
-- Reverse-engineered values (source attribution: Whitetooth).
local BASE_MANA_REGEN_PER_SPI = {
    [1] = 0.034965, [2] = 0.034191, [3] = 0.033465, [4] = 0.032526, [5] = 0.031661,
    [6] = 0.031076, [7] = 0.030523, [8] = 0.029994, [9] = 0.029307, [10] = 0.028661,
    [11] = 0.027584, [12] = 0.026215, [13] = 0.025381, [14] = 0.0243, [15] = 0.023345,
    [16] = 0.022748, [17] = 0.021958, [18] = 0.021386, [19] = 0.02079, [20] = 0.020121,
    [21] = 0.019733, [22] = 0.019155, [23] = 0.018819, [24] = 0.018316, [25] = 0.017936,
    [26] = 0.017576, [27] = 0.017201, [28] = 0.016919, [29] = 0.016581, [30] = 0.016233,
    [31] = 0.015994, [32] = 0.015707, [33] = 0.015464, [34] = 0.015204, [35] = 0.014956,
    [36] = 0.014744, [37] = 0.014495, [38] = 0.014302, [39] = 0.014094, [40] = 0.013895,
    [41] = 0.013724, [42] = 0.013522, [43] = 0.013363, [44] = 0.013175, [45] = 0.012996,
    [46] = 0.012853, [47] = 0.012687, [48] = 0.012539, [49] = 0.012384, [50] = 0.012233,
    [51] = 0.012113, [52] = 0.011973, [53] = 0.011859, [54] = 0.011714, [55] = 0.011575,
    [56] = 0.011473, [57] = 0.011342, [58] = 0.011245, [59] = 0.01111, [60] = 0.010999,
}

-- Returns a sane, non-secret positive number or nil.
local function SanitizeRate(v)
    if type(v) == "number" and v > 0 and v < 100000 then
        return v
    end
    return nil
end

-- Client-provided mana regen (active, casting), in mana per second.
-- This is the authoritative figure on the client (it already includes gear,
-- buffs and level scaling). Returns nil when the API is missing or the values
-- are unreadable (e.g. restricted/secret in combat).
function FMR:GetClientRegenPerSec()
    if not GetManaRegen then
        return nil
    end
    local ok, rawActive, rawCasting = pcall(GetManaRegen)
    if not ok then
        return nil
    end
    local SafeNumber = self.GetSafeNumber
    local activeNum = SanitizeRate(SafeNumber(rawActive))
    local castingNum = SanitizeRate(SafeNumber(rawCasting))
    if activeNum then
        return activeNum, castingNum
    end
    if castingNum then
        return castingNum, castingNum
    end
    return nil
end

-- Spirit + intellect fallback formula (per second, out of combat):
-- 0.001 + SPI * base[level] * sqrt(INT)
-- Used only when the client API is unavailable; it ignores gear/buff bonuses,
-- so it can differ from the real in-game figure.
function FMR:GetSpiritRegenPerSec()
    local SafeNumber = self.GetSafeNumber
    local spirit, intellect, level
    if UnitStat then
        local ok, raw = pcall(UnitStat, "player", 5)
        spirit = ok and SafeNumber(raw) or nil
        ok, raw = pcall(UnitStat, "player", 4)
        intellect = ok and SafeNumber(raw) or nil
    end
    if UnitLevel then
        local ok, raw = pcall(UnitLevel, "player")
        level = ok and SafeNumber(raw) or nil
    end
    if not spirit or spirit <= 0 then
        return nil
    end
    -- No fallback level: guessing wrong (e.g. 80 on a max-60 server) would use
    -- the wrong base value. Without a readable level, skip the formula and
    -- let the measured fallback take over instead.
    if not level or level < 1 then
        return nil
    end
    level = math.floor(level)
    local base = BASE_MANA_REGEN_PER_SPI[level]
    if not base then
        return nil
    end
    intellect = math.max(1, intellect or 1)
    return SanitizeRate(0.001 + spirit * base * (intellect ^ 0.5))
end

-- ============================================================================
-- FALLBACK: measured regen (delta of readable mana over a tick window)
-- Only used when both the client API and the spirit formula fail.
-- ============================================================================
local MEASURE_TICK_INTERVAL = 2.0
local MAX_MEASURE_RATE = 100000

function FMR:StartRegenMeasure()
    local cur = self:ReadManaValues()
    self.measuredManaStart = cur
    self.measuredManaStartTime = cur and GetTime() or nil
end

function FMR:StopRegenMeasure()
    self.measuredManaStart = nil
    self.measuredManaStartTime = nil
end

function FMR:UpdateRegenMeasure()
    if self.stateMode ~= "REGEN" then
        self:StopRegenMeasure()
        return
    end
    if not self.measuredManaStartTime then
        self:StartRegenMeasure()
        return
    end
    local cur = self:ReadManaValues()
    if not cur then
        return
    end
    local elapsed = GetTime() - self.measuredManaStartTime
    if elapsed >= MEASURE_TICK_INTERVAL then
        local delta = (cur - (self.measuredManaStart or cur)) / elapsed
        if delta > 0 and delta < MAX_MEASURE_RATE then
            self.measuredRegenPerSec = delta
        end
        self.measuredManaStart = cur
        self.measuredManaStartTime = GetTime()
    end
end

-- Refreshes the cached mana regeneration rate (per second).
-- Order of preference:
--   1. Client API (GetManaRegen) - authoritative, includes gear/buffs.
--      The last readable value is kept so combat-restricted reads don't blank it.
--   2. Spirit + intellect formula - only when no client value was ever read.
--   3. Measured mana delta over a tick window - last resort.
function FMR:RefreshRegenRates()
    local activeNum, castingNum = self:GetClientRegenPerSec()
    if activeNum then
        self.lastClientRegenPerSec = activeNum
        self.lastClientCastingRegenPerSec = castingNum or activeNum
    end

    local active = activeNum or self.lastClientRegenPerSec
    local casting = castingNum or self.lastClientCastingRegenPerSec or active

    if not active then
        local spiritRate = self:GetSpiritRegenPerSec()
        active = spiritRate
        casting = casting or spiritRate
    end

    if not active then
        local measured = SanitizeRate(self.measuredRegenPerSec)
        active = measured
        casting = casting or measured
    end

    self.cachedRegenPerSec = active
    self.cachedCastingRegenPerSec = casting
end

-- Returns the best available estimate in mana per second (client value first).
function FMR:GetBestRegenPerSec()
    self:RefreshRegenRates()
    return self.cachedRegenPerSec or self.cachedCastingRegenPerSec
end

function FMR:GetRegenDisplay()
    local perSec = self:GetBestRegenPerSec()
    if type(perSec) == "number" and perSec > 0 then
        return string.format("+%.0f mp5", perSec * 5), string.format("%.1f/s", perSec)
    end
    return "Regen", nil
end

function FMR:GetTickRemaining()
    if self.stateMode ~= "REGEN" or not self.regenAnchorTime then
        return 0
    end
    local now = GetTime()
    local rem = REGEN_TICK_INTERVAL - ((now - self.regenAnchorTime) % REGEN_TICK_INTERVAL)
    if rem <= 0 or rem > REGEN_TICK_INTERVAL then
        return REGEN_TICK_INTERVAL
    end
    return rem
end
