-- The clan's fresh-kill pile without the game's timed decay (operator 2026-10-30: the pause menu still showed the
-- pile running down on a minute timer - with hunting feeding the pile, that should be off). config/hunting.ini [Pile]
-- Decay = 0 (the default). The decay is the pile component's own tick (SwtAdventureFreshKillPileComponent on the game
-- state - it has no settings to read; VM 2026-10-30: its tick off, the countdown stood still at 49 s, on it ran):
-- switched off whenever the HUD comes (a new world has a new pile), and the pause menu's pile card no longer shows a
-- countdown that doesn't run.
local Pile = {}
local WaCa, log
local decay = false
local stopped = nil                 -- the pile component last stopped (its path), for the log

local function stopDecay()
    for _, comp in ipairs(FindAllOf("SwtAdventureFreshKillPileComponent") or {}) do
        pcall(function()
            if not comp:IsValid() then return end
            if comp:IsComponentTickEnabled() then comp:SetComponentTickEnabled(false) end
            local path = comp:GetFullName()
            if path ~= stopped then
                stopped = path
                log("pile: the fresh-kill pile's timed decay is off")
            end
        end)
    end
end

local function hideTimer()
    for _, card in ipairs(FindAllOf("GuiPauseFreshKillInformationControl") or {}) do
        pcall(function()
            if card:IsValid() and card.mcGuiFreshKillTimer and card.mcGuiFreshKillTimer:IsValid() then
                card.mcGuiFreshKillTimer:SetVisibility(1)                 -- (collapsed)
            end
        end)
    end
end

function Pile.Init(c)
    WaCa, log = c.WaCa, c.log
    local ini = WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    decay = ((ini["Pile"] or {}).Decay or "0") == "1"
    log("pile: the game's fresh-kill decay %s", decay and "on (as the game has it)" or "off")
    if decay then return end
    WaCa.On("ScreenShown", function(screen)
        local name = screen:GetClass():GetFName():ToString()
        if name:find("^WBP_GuiHudGame") then
            ExecuteInGameThread(stopDecay)
        elseif name:find("Pause") then
            ExecuteInGameThread(function() stopDecay() hideTimer() end)
        end
    end)
end

return Pile
