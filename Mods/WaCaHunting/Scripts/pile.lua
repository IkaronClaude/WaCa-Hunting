-- The clan's fresh-kill pile without the game's timed decay (operator 2026-10-30: the pause menu still showed the
-- pile running down on a minute timer - with hunting feeding the pile, that should be off). config/hunting.ini [Pile]
-- Decay = 0 (the default). The decay is the pile component's own tick (SwtAdventureFreshKillPileComponent on the game
-- state - it has no settings to read; VM 2026-10-30: its tick off, the countdown stood still at 49 s, on it ran):
-- switched off whenever the HUD comes (a new world has a new pile), and the pause menu's pile card no longer shows a
-- countdown that doesn't run.
--
-- EVERYTHING ON THE PILE (tickets.md "Fresh kill without hunger": "force depositing EVERYTHING in the inventory at the
-- pile"). [Pile] Deposit = 1: when the pile screen opens (talking to the pile's cat), every kind of fresh-kill you
-- carry goes on - as much as the pile takes (the game's own limit: the pile stays under full). Done with the screen's
-- own commands, as a player would: each kind in turn, its amount raised (ShoulderR) till the game stops it, then
-- confirmed (Button_Confirm) - the game moves the items and counts the points. Close = 1 closes the screen after.
-- (The screen's rules, read in the exe 2026-10-31: ShoulderL/R or TriggerL/R -1/+1 on the amount, capped by what you
-- carry and by points x amount + the pile < 100; VM: 2 of 10 rats went on a pile at 91 - +8 points, 99.)
local Pile = {}
local WaCa, log
local decay = false
local deposit, closeAfter = true, false
local CMD = { Up = 1, Down = 2, Right = 3, Left = 4, Back = 6, More = 10, Confirm = 26 }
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

-- --- everything on the pile ---

local function controller()
    local pc
    pcall(function() pc = FindFirstOf("PlayerController") end)
    return pc
end

local function press(screen, command)
    local pc = controller()
    pcall(function()
        screen:OnListenCommand(command, 0, pc)          -- (pressed, then released - as a key)
        screen:OnListenCommand(command, 1, pc)
    end)
end

local function text(w)
    local t = ""
    pcall(function() t = w:GetText():ToString() end)
    return t
end

local function amountOf(screen) return tonumber(text(screen.mcGuiItemQuantity):match("%d+")) or 0 end
local function currentOf(screen)
    local n = ""
    pcall(function() n = screen.CurrentItem:GetFName():ToString() end)
    return n
end

local STEP = 80                     -- ms between two presses (the screen updates its labels in between)

-- one kind: raise the amount till the game stops it, then confirm; done() after
local function depositHere(screen, run, done)
    local tries = 0
    local function more()
        if not screen:IsValid() then return end
        local before = amountOf(screen)
        press(screen, CMD.More)
        ExecuteInGameThreadWithDelay(STEP, function()
            if not screen:IsValid() then return end
            tries = tries + 1
            if amountOf(screen) > before and tries < 200 then return more() end
            local n = amountOf(screen)
            if n <= 0 then return done() end
            local kind = text(screen.mcGuiItemName)
            press(screen, CMD.Confirm)
            ExecuteInGameThreadWithDelay(STEP * 4, function()
                if not screen:IsValid() then return end
                run.given[#run.given + 1] = string.format("%d %s (%s pts)", n, kind, text(screen.mcGuiTextAddPoints))
                done()
            end)
        end)
    end
    more()
end

-- move one way; moved(true) when the selection changed
local function move(screen, command, moved)
    local before = currentOf(screen)
    press(screen, command)
    ExecuteInGameThreadWithDelay(STEP, function()
        if screen:IsValid() then moved(currentOf(screen) ~= before) end
    end)
end

-- the grid, row by row (a snake), from its top-left; every kind visited once
local function depositAll(screen)
    local run = { given = {}, seen = {} }
    local dir = CMD.Right
    local function finish()
        if not screen:IsValid() then return end
        log("pile: %s - the pile: %s", #run.given > 0 and ("on the pile: " .. table.concat(run.given, ", ")) or "nothing went on",
            text(screen.mcGuiFreshKillPileStatus))
        if closeAfter then press(screen, CMD.Back) end
    end
    local function here(after)
        local id = currentOf(screen)
        if run.seen[id] then return after() end
        run.seen[id] = true
        depositHere(screen, run, after)
    end
    local function row()
        here(function()
            move(screen, dir, function(moved)
                if moved then return row() end
                move(screen, CMD.Down, function(down)
                    if not down then return finish() end
                    dir = (dir == CMD.Right) and CMD.Left or CMD.Right
                    row()
                end)
            end)
        end)
    end
    -- (to the top-left first)
    local n = 0
    local function home()
        n = n + 1
        if n > 8 then return row() end
        move(screen, n <= 4 and CMD.Up or CMD.Left, function() home() end)
    end
    home()
end

function Pile.Init(c)
    WaCa, log = c.WaCa, c.log
    local ini = WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    local sec = ini["Pile"] or {}
    decay = (sec.Decay or "0") == "1"
    deposit = (sec.Deposit or "1") ~= "0"
    closeAfter = (sec.Close or "0") == "1"
    log("pile: the game's fresh-kill decay %s; everything you carry onto the pile when its screen opens: %s", decay and "on (as the game has it)" or "off",
        deposit and (closeAfter and "on (the screen closes after)" or "on") or "off")
    if deposit then
        WaCa.On("ScreenShown", function(screen)
            local ok, isPile = pcall(function() return screen:IsA(StaticFindObject("/Script/Wrc.GuiPopupFreshKill")) end)
            if ok and isPile then
                ExecuteInGameThreadWithDelay(400, function() if screen:IsValid() then depositAll(screen) end end)
            end
        end)
    end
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
