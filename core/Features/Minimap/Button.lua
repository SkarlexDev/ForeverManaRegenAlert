-- ============================================================================
-- ForeverManaRegenAlert - Minimap launcher (LibDataBroker + LibDBIcon via SKLib)
-- ============================================================================
local ForeverManaRegenAlert = LibStub("AceAddon-3.0"):GetAddon("ForeverManaRegenAlert")
local FMR = ForeverManaRegenAlert
local MINIMAP_ICON_NAME = FMR.MINIMAP_ICON_NAME
local MINIMAP_ICON_TEXTURE = FMR.MINIMAP_ICON_TEXTURE

function FMR:UpdateMinimapButtonVisibility()
    if not self.minimapDBIcon or not self.db then return end
    self.db.hide = self.db.showMinimapButton == false
    if self.db.hide then
        self.minimapDBIcon:Hide(MINIMAP_ICON_NAME)
    else
        self.minimapDBIcon:Show(MINIMAP_ICON_NAME)
    end
end

function FMR:InitMinimapButton()
    local ok, err = pcall(function()
        local broker = LibStub("LibDataBroker-1.1", true)
        local minimapIcons = LibStub("LibDBIcon-1.0", true)
        if not broker or not minimapIcons then return end

        local dataObject = broker:GetDataObjectByName(MINIMAP_ICON_NAME)
        if not dataObject then
            dataObject = broker:NewDataObject(MINIMAP_ICON_NAME, {
                type = "launcher",
                text = "Forever Mana Regen Alert",
                icon = MINIMAP_ICON_TEXTURE,
                OnClick = function(_, mouseButton)
                    if mouseButton == "RightButton" then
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
                end,
                OnTooltipShow = function(tooltip)
                    tooltip:AddLine("Forever Mana Regen Alert")
                    tooltip:AddLine("Left-click to open settings.", 1, 1, 1)
                    tooltip:AddLine("Right-click to start/stop the 5s test timer.", 1, 1, 1)
                end,
            })
        end

        self.minimapDBIcon = minimapIcons
        if not minimapIcons:IsRegistered(MINIMAP_ICON_NAME) then
            minimapIcons:Register(MINIMAP_ICON_NAME, dataObject, self.db)
        end
        self.minimapButton = minimapIcons:GetMinimapButton(MINIMAP_ICON_NAME)
        self:UpdateMinimapButtonVisibility()
    end)
    if not ok then
        -- Never let a minimap API issue break the bar
        self:PrintLog("Minimap button unavailable: " .. tostring(err))
    end
end
