-- Wind (tickets.md 9, operator 2026-10-27 "FUTURE: WIND DIRECTION" - EXPERIMENTAL, off): the wind blows from a
-- direction that shifts a little every few in-game hours. Prey that hunts by scent (Kinds - all but birds) smells a
-- cat that stands upwind of it - the wind carrying the cat's scent to it - within Range: it NOTICES the cat, the game's
-- own way (AWrcRoamingEnemy::OnCharacterDetected - as if it had heard or seen it), so what a noticed prey does
-- follows: with [Prey] NoFight it runs off and is gone (peace.lua), else the game's reaction. (Hunting's flee - a move
-- order - doesn't move the open world's prey: 0 cm, VM 2026-11-02.) So a hunter circles round to come at its prey
-- downwind. The wind's direction is said when it
-- turns ("The wind blows from the north-west"), in the world map's compass (map up = world +X: north; right = +Y:
-- east). config/hunting.ini [Wind].
local Wind = {}

local WaCa, log
local cfg = { on = false, range = 1500, cone = 45, kinds = {}, everyHours = 3, drift = 60, announce = true,
              again = 20, factors = {}, wary = 2 }
local from                     -- the direction the wind comes FROM (yaw, degrees: 0 = north, 90 = east)
local smelt = {}               -- prey path -> os.clock() when it last smelt your cat
local preyValues

local NAMES = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }
function Wind.Name(yaw)
    return NAMES[(math.floor(((yaw % 360) + 22.5) / 45) % 8) + 1]
end
function Wind.From() return from end

local function preyKind(value)
    if not preyValues then
        preyValues = {}
        pcall(function()
            StaticFindObject("/Script/SwtQuest.ESwtQuestCharacterType"):ForEachName(function(name, v)
                preyValues[v] = (name:ToString():gsub("^.*::", ""):gsub("^Weak", ""))
            end)
        end)
    end
    local kind = preyValues[value]
    return kind and cfg.kinds[kind] and kind or nil
end

-- (said once the world is up: a wind set in the menus - the game loads the last save for the main menu's preview cat -
-- was announced over the main menu, operator 2026-11-04; it waits for the game's HUD)
local hudUp, unsaid = false, nil
local function announce(text)
    if hudUp then WaCa.Emit("ShowLine", text) else unsaid = text end
end
local function turn(why, yaw)
    local was = from
    from = yaw % 360
    WaCa.Publish("world.wind", from, true)
    log("wind: from the %s (%.0f deg) - %s", Wind.Name(from), from, why)
    if cfg.announce and (not was or Wind.Name(was) ~= Wind.Name(from)) then
        announce("The wind blows from the " .. Wind.Name(from) .. ".")
    end
end

-- your cat upwind of a prey that hunts by scent, within Range: the wind carries the scent to it
local function check()
    if not from then return end
    local pawn
    for _, c in ipairs(FindAllOf("SwtPlayerController") or {}) do
        if c:IsValid() and c.Player and c.Pawn and c.Pawn:IsValid() then pawn = c.Pawn end
    end
    if not pawn or (WaCa.InMenu and WaCa.InMenu()) then return end
    local p = pawn:K2_GetActorLocation()
    -- (the way the wind blows TO)
    local to = math.rad(from + 180)
    local wx, wy = math.cos(to), math.sin(to)
    local cosCone = math.cos(math.rad(cfg.cone))
    local now = os.clock()
    for _, c in ipairs(FindAllOf("BP_Exploration_Character_Base_C") or {}) do
        pcall(function()
            if not (c:IsValid() and not c.bHidden) then return end
            local kind = preyKind(c.CharacterType)
            if not kind then return end
            local q = c:K2_GetActorLocation()
            local dx, dy = q.X - p.X, q.Y - p.Y
            local d = math.sqrt(dx * dx + dy * dy)
            -- (harder prey is warier - operator 2026-10-27 "by prey difficulty": [PreyFactor] 0.5 (a rabbit) smells your
            -- cat from twice as far, up to Wary x Range)
            local f = cfg.factors[kind] or 1
            local range = cfg.range * math.min(cfg.wary, math.max(1, 1 / math.max(f, 0.01)))
            if d > range or d < 1 then return end
            -- (cat -> prey along the wind: the scent reaches it)
            if (dx * wx + dy * wy) / d < cosCone then return end
            local path = (c:GetFullName():gsub("^%S+ ", ""))
            if smelt[path] and now - smelt[path] < cfg.again then return end
            smelt[path] = now
            log("wind: a %s smells your cat (upwind of it, %.1f m; it smells to %.0f m) - it notices it", kind, d / 100,
                range / 100)
            -- (the prey by its object path: an actor can't cross to other mods - the event stayed in this one, where
            -- nothing listens; EVENTS.md exercise 2026-11-05)
            WaCa.Emit("PreyScented", path, kind, d)
            c:OnCharacterDetected(pawn)
        end)
    end
end

function Wind.Init(c)
    WaCa, log = c.WaCa, c.log
    local ini = WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    local w = ini["Wind"] or {}
    cfg.on = (w.On or "0") == "1"
    cfg.range = (tonumber(w.Range or "") or cfg.range / 100) * 100
    cfg.cone = tonumber(w.Cone or "") or cfg.cone
    cfg.everyHours = tonumber(w.EveryHours or "") or cfg.everyHours
    cfg.drift = tonumber(w.Drift or "") or cfg.drift
    cfg.announce = (w.Announce or "1") == "1"
    for k in (w.Kinds or "Mice, Squirrel, Rabbit"):gmatch("[^,%s]+") do cfg.kinds[k] = true end
    cfg.wary = tonumber(w.Wary or "") or cfg.wary
    for k, v in pairs(ini["PreyFactor"] or {}) do
        if k ~= "__order" and tonumber(v) then cfg.factors[k] = tonumber(v) end
    end
    log("wind: %s (scent reaches %.0f m downwind, cone %d deg)", cfg.on and "on" or "off", cfg.range / 100, cfg.cone)
    if not cfg.on then return end
    -- (the first wind when the world is up; it turns every EveryHours in-game hours - WaCa Clan Life's clock - by up to
    -- Drift degrees either way)
    local hours = 0
    WaCa.On("ScreenShown", function(screen)
        if from or not screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then return end
        turn("the day's first wind", math.random(0, 359))
    end)
    WaCa.On("HourChanged", function()
        hours = hours + 1
        if from and hours % math.max(1, cfg.everyHours) == 0 then
            turn("it turns", from + math.random(-cfg.drift, cfg.drift))
        end
    end)
    WaCa.On("ScreenShown", function(screen)
        if not screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then return end
        hudUp = true
        if unsaid then
            local text = unsaid
            unsaid = nil
            ExecuteInGameThreadWithDelay(3000, function() if hudUp then WaCa.Emit("ShowLine", text) end end)
        end
    end)
    WaCa.On("ScreenHidden", function(screen)
        if screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then hudUp = false end
    end)
    -- (a mod - or a story - can set it: WaCa.Emit("SetWind", <degrees from>))
    WaCa.On("SetWind", function(yaw) if tonumber(yaw) then turn("set", tonumber(yaw)) end end)
    local function loop()
        local ok, err = pcall(check)
        if not ok then log("wind: %s", tostring(err)) end
        ExecuteInGameThreadWithDelay(1000, loop)
    end
    ExecuteInGameThreadWithDelay(1000, loop)
    -- (a mod reloaded with the world up: a wind now)
    ExecuteInGameThreadWithDelay(5000, function() if not from and WaCa.CurrentSlot() then turn("the wind now", math.random(0, 359)) end end)
end

return Wind
