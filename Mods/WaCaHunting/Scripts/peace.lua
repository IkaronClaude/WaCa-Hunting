-- Small prey runs, it doesn't fight (operator 2026-10-30: "I just need the prey to flee instead of charging you to
-- battle"; "if you fail the first jump, it's gone"). For the kinds in config/hunting.ini [Prey] NoFight (game names -
-- each covers its Weak* variant; rats and the rest keep the game's ways):
-- * touching one starts no fight: WaCa Core's native side drops ASwtAdventureCharacter::OnEncounterOverlap for them
--   (its encounter capsule's collision off didn't stop it, VM 2026-10-30);
-- * one that DETECTS your cat (the game's own detection: it hears you on loud ground unless you sneak, or sees you -
--   AWrcRoamingEnemy::OnCharacterDetected) runs away instead of charging: its AI stops (the behaviour tree's chase),
--   it dashes off from your cat and is gone after FleeSeconds - into the undergrowth;
-- * a pounce that misses - the roll, or heard on loud ground while the pounce plays (hunting.lua [Chance] Noise: the
--   game's own detection stops once the pounce starts) - ends the same way: the prey is gone.
-- WaCaNative.log: "[prey] ... - no fight"; UE4SS.log: "prey: ... runs off".
local Peace = {}
local WaCa, log
local listed = {}                   -- CharacterType value -> true
local gone = {}                     -- prey path -> true (ran off)
local cfg = { distance = 600, seconds = 1.5 }

local function pathOf(o) return (o:GetFullName():gsub("^%S+ ", "")) end

local function playerPawn()
    for _, c in ipairs(FindAllOf("SwtPlayerController") or {}) do
        if c:IsValid() and c.Player and c.Pawn and c.Pawn:IsValid() then return c.Pawn end
    end
end

local function runAway(prey, why)
    if not (prey and prey:IsValid()) then return end
    local id = pathOf(prey)
    if gone[id] then return end
    local kind
    pcall(function() kind = prey.CharacterType end)
    if not listed[kind] then return end
    gone[id] = true
    local ok, err = pcall(function()
        local cat = playerPawn()
        local p = prey:K2_GetActorLocation()
        local c = cat and cat:K2_GetActorLocation() or p
        local dx, dy = p.X - c.X, p.Y - c.Y
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1 then dx, dy, len = 1, 0, 1 end
        local controller = prey:GetController()
        -- (its behaviour tree would chase the cat again next frame: its logic stops - it is leaving for good)
        pcall(function() controller.BrainComponent:StopLogic("WaCa: the prey runs off") end)
        StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToLocation(controller,
            { X = p.X + dx / len * cfg.distance, Y = p.Y + dy / len * cfg.distance, Z = p.Z })
        log("prey: %s runs off (%s)", prey:GetFName():ToString(), why)
    end)
    if not ok then log("prey: running off failed (%s)", tostring(err)) end
    -- gone: hidden, no collision, its markers off - the game's generator keeps its creature, just not here
    ExecuteInGameThreadWithDelay(math.floor(cfg.seconds * 1000), function()
        local a = StaticFindObject(id)
        if not (a and a:IsValid()) then return end
        pcall(function()
            a:SetActorHiddenInGame(true)
            a:SetActorEnableCollision(false)
            pcall(function() a.BP_AdventureWidgetComponent:SetVisibility(false, true) end)
            pcall(function() a.BP_ExplorationMarker_WidgetComponent:SetVisibility(false, true) end)
        end)
    end)
end

function Peace.Init(c)
    WaCa, log = c.WaCa, c.log
    local ini = WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    local p = ini["Prey"] or {}
    local list = p.NoFight
    if list == nil then list = "Mice, Squirrel, Rabbit, Bird" end
    cfg.distance = tonumber(p.RunDistance or "") or cfg.distance
    cfg.seconds = tonumber(p.FleeSeconds or "") or cfg.seconds
    local kinds = {}
    for k in tostring(list):gmatch("[^,%s]+") do kinds[k] = true end
    -- the kinds' values in the game's ESwtQuestCharacterType (WeakMice counts as Mice)
    local values = {}
    pcall(function()
        StaticFindObject("/Script/SwtQuest.ESwtQuestCharacterType"):ForEachName(function(n, v)
            local name = n:ToString():gsub("^.*::", ""):gsub("^Weak", "")
            if kinds[name] then values[#values + 1] = tostring(v) listed[v] = true end
        end)
    end)
    if not WaCa.Command("PreyPeace|" .. table.concat(values, ",")) then
        log("prey: WaCa Core is too old for small prey without fights")
    end
    log("prey: %s run off instead of fighting (%d kinds)", list ~= "" and list or "none", #values)
    if #values == 0 then return end
    -- it detects your cat: off it goes
    WaCa.Watch("OnCharacterDetected", "/Script/Wrc.WrcRoamingEnemy", "WaCaPreyDetected", "post", "detectedCharacter")
    WaCa.On("WaCaPreyDetected", function(prey, who)
        local cat = playerPawn()
        if not (cat and who and who.IsValid and who:IsValid() and who:GetAddress() == cat:GetAddress()) then return end
        runAway(prey, "it noticed your cat")
    end)
    -- a pounce that missed: gone
    WaCa.On("HuntMissed", function(_, preyName, _, _, pct)
        local prey = StaticFindObject((tostring(preyName):gsub("^%S+ ", "")))
        runAway(prey, pct == "heard" and "it heard your cat" or "the pounce missed")
    end)
    -- (a new world: the creatures there are new)
    WaCa.On("ScreenShown", function(screen)
        if screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then gone = {} end
    end)
end

return Peace
