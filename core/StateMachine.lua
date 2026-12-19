-- ============================================================================
-- ForeverManaRegenAlert - State machine
--   "FULL"  -> Stopped completely, nothing casting
--   "FSR"   -> 5-second countdown after spending mana
--   "REGEN" -> Active 2s tick bar while recovering spent mana
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local FSR_DURATION = FMR.FSR_DURATION
local REGEN_TICK_INTERVAL = FMR.REGEN_TICK_INTERVAL

FMR.stateMode = "FULL"
FMR.lastManaCastTime = nil
FMR.regenAnchorTime = nil
FMR.cachedRegenPerSec = nil
FMR.cachedCastingRegenPerSec = nil
FMR.estimatedManaDeficit = 0
FMR.lastRegenUpdateTime = nil
-- Observation state used to detect a full (capped) mana pool even when the
-- client doesn't expose readable mana values.
FMR.lastObservedMana = nil
FMR.lastTickSampleMana = nil
FMR.lastTickSampleTime = nil
-- Measured regen fallback (see Regen.lua)
FMR.measuredRegenPerSec = nil
FMR.measuredManaStart = nil
FMR.measuredManaStartTime = nil
-- Last readable client regen figures (kept so combat restrictions don't blank)
FMR.lastClientRegenPerSec = nil
FMR.lastClientCastingRegenPerSec = nil
-- Test 5s timer (preview) state: set by StartTestTimer, cleared by StopTestTimer
-- or automatically when real mana is spent. The preview auto-expires after
-- the 5s countdown plus one regen tick so it never runs forever.
FMR.testActive = false
FMR.testManaBaseline = nil
FMR.testEndTime = nil
local TEST_PREVIEW_DURATION = FSR_DURATION + REGEN_TICK_INTERVAL

function FMR:IsTestActive()
    return self.testActive == true
end

function FMR:StartTestTimer()
    if not self:HasManaPool() then
        return false
    end
    if self.testActive then
        return false
    end
    -- Remember the mana level when the test begins so a real drop below this
    -- baseline cancels the preview (we don't mistake our own fake timer for a
    -- real mana spend).
    local cur = self:ReadManaValues()
    self.testManaBaseline = cur
    -- OnManaSpellCast clears testActive (it treats a cast as real mana spend),
    -- so mark the test active only after starting the fake 5s countdown.
    self:OnManaSpellCast(100)
    self.testActive = true
    self.testEndTime = GetTime() + TEST_PREVIEW_DURATION
    if self.settingsFrame and self.UpdateTestButtonLabel then
        self:UpdateTestButtonLabel()
    end
    return true
end

function FMR:StopTestTimer()
    if not self.testActive then
        return false
    end
    self.testActive = false
    self.testManaBaseline = nil
    self.testEndTime = nil
    self:SetStateFull()
    if self.settingsFrame and self.UpdateTestButtonLabel then
        self:UpdateTestButtonLabel()
    end
    return true
end

function FMR:ToggleTestTimer()
    if self.testActive then
        return self:StopTestTimer()
    end
    return self:StartTestTimer()
end

function FMR:SetStateFull()
    self.stateMode = "FULL"
    self.lastManaCastTime = nil
    self.regenAnchorTime = nil
    self.estimatedManaDeficit = 0
    self.lastRegenUpdateTime = nil
    self.lastTickSampleMana = nil
    self.lastTickSampleTime = nil
    if self.StopRegenMeasure then
        self:StopRegenMeasure()
    end
end

function FMR:SyncStateMachine()
    local now = GetTime()
    local cur, maxVal = self:ReadManaValues()

    -- 0. No mana pool -> nothing to track, always idle.
    if not self:HasManaPool() then
        if self.stateMode ~= "FULL" or self.testActive then
            self.testActive = false
            self.testManaBaseline = nil
            self.testEndTime = nil
            self:SetStateFull()
        end
        return
    end

    -- 0b. Test timer: if real mana is actually spent while previewing, leave
    -- the test and let the normal flow take over from the real cast.
    if self.testActive then
        if self.testEndTime and now >= self.testEndTime then
            self:StopTestTimer()
            return
        end
        local baseline = self.testManaBaseline
        local spentReal = cur and baseline and (cur < baseline - 1)
        if spentReal then
            self.testActive = false
            self.testManaBaseline = nil
            self.testEndTime = nil
            self:OnManaSpellCast(nil)
            return
        end
        -- Keep the baseline fresh if mana grows during the test.
        if cur and baseline and cur > baseline then
            self.testManaBaseline = cur
        end
    end

    -- 1. Exact/full check when numeric mana values are readable (or via percentage)
    -- Skipped while the test timer is running: the preview simulates a cast even
    -- when the player is at full mana.
    if not self.testActive then
        if cur and maxVal and maxVal > 0 then
            self.estimatedManaDeficit = math.max(0, maxVal - cur)
        end

        if self:IsManaFull(cur, maxVal) then
            self:SetStateFull()
            self.lastObservedMana = cur
            return
        end
    end

    -- 1b. Readable mana dropped while idle -> a mana-cost spell was cast.
    local dropped = cur and self.lastObservedMana and (cur < self.lastObservedMana - 1)
    self.lastObservedMana = cur
    if dropped and self.stateMode == "FULL" then
        self:OnManaSpellCast(nil)
        return
    end

    -- 2. Active 5-second rule countdown after casting a mana spell
    if self.lastManaCastTime then
        local elapsed = now - self.lastManaCastTime
        if elapsed >= FSR_DURATION then
            self.lastManaCastTime = nil
            self.stateMode = "REGEN"
            self.regenAnchorTime = now
            self.lastRegenUpdateTime = now
            self.lastTickSampleMana = cur
            self.lastTickSampleTime = now
            if self.StartRegenMeasure then
                self:StartRegenMeasure()
            end
        else
            self.stateMode = "FSR"
        end
        return
    end

    -- 3. Active regeneration phase (only runs until estimated deficit is recovered)
    if self.stateMode == "REGEN" then
        -- During the test preview, skip the real-mana stop conditions so the
        -- simulated tick can run its course even when the player is at 100%.
        if self.testActive then
            return
        end

        if not cur or not maxVal then
            local dt = self.lastRegenUpdateTime and (now - self.lastRegenUpdateTime) or 0
            self.lastRegenUpdateTime = now
            local rate = self.cachedRegenPerSec or self.cachedCastingRegenPerSec
            if not (type(rate) == "number" and rate > 0) then
                rate = (self.GetBestRegenPerSec and self:GetBestRegenPerSec()) or 10
            end
            if rate > 0 and dt > 0 then
                self.estimatedManaDeficit = math.max(0, self.estimatedManaDeficit - (rate * dt))
            end
            if self.estimatedManaDeficit <= 0 then
                self:SetStateFull()
                return
            end
        end

        -- 3b. Capped-mana detection: if the readable mana did not increase over a
        -- full regen tick window, the pool is full -> stop immediately.
        if cur and self.lastTickSampleMana then
            local tickWindow = REGEN_TICK_INTERVAL
            if self.lastTickSampleTime and (now - self.lastTickSampleTime) >= tickWindow then
                if cur <= self.lastTickSampleMana then
                    self:SetStateFull()
                    return
                end
                self.lastTickSampleMana = cur
                self.lastTickSampleTime = now
            end
        end
    end
end

function FMR:OnManaSpellCast(manaCost)
    if not self:HasManaPool() then
        return
    end
    -- A real mana cast ends any active test preview (StartTestTimer sets the
    -- flag only after this call, so the test itself is not cancelled here).
    if self.testActive then
        self.testActive = false
        self.testManaBaseline = nil
        self.testEndTime = nil
    end
    local now = GetTime()
    self.lastManaCastTime = now
    self.regenAnchorTime = nil
    self.lastRegenUpdateTime = now
    self.stateMode = "FSR"

    local cur, maxVal = self:ReadManaValues()
    if cur and maxVal and maxVal > 0 then
        self.estimatedManaDeficit = math.max(0, maxVal - cur)
    elseif manaCost and manaCost > 0 then
        self.estimatedManaDeficit = self.estimatedManaDeficit + manaCost
    end
end
