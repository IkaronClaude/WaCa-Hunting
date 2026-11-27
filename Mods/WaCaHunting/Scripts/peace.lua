-- Small prey runs, it doesn't fight (operator 2026-10-30: "I just need the prey to flee instead of charging you to
-- battle"; "if you fail the first jump, it's gone"). For the kinds in config/hunting.ini [Prey] NoFight (game names -
-- each covers its Weak* variant; rats and the rest keep the game's ways):
-- * touching one starts no fight: WaCa Core's native side drops ASwtAdventureCharacter::OnEncounterOverlap for them
--   (its encounter capsule's collision off didn't stop it, VM 2026-10-30);
-- * one that DETECTS your cat (the game's own detection: it hears you on loud ground unless you sneak, or sees you -
--   AWrcRoamingEnemy::OnCharacterDetected) runs away instead of charging: its AI stops (the behaviour tree's chase),
--   it dashes off from your cat and is gone after FleeSeconds - into the undergrowth;
-- * a pounce whose chance roll misses (hunting.lua [Chance]) ends the same way: the prey is gone - it bolts the moment
--   your cat leaps (WaCa Core rolls at the jump);
-- * THE POUNCE WALK (operator 2026-10-30): pressing pounce hands your cat to the game - it walks it in, then leaps - and
--   during that walk the game's detection is off. Loud ground (the game's own Loud areas) still gives the cat away
--   here: on it when the pounce starts, or stepping onto it before the leap - the prey spots it and runs, the pounce
--   fails (Core's HuntFail); your cat's walk and leap carry on into nothing.
-- WaCaNative.log: "[prey] ... - no fight"; UE4SS.log: "prey: ... runs off".
local Peace = {}
local WaCa, log
local listed = {}                   -- CharacterType value -> true
local gone = {}                     -- prey path -> true (ran off)
local cfg = { distance = 600, seconds = 1.5, sight = false, sightType = 5 }

local function pathOf(o) return (o:GetFullName():gsub("^%S+ ", "")) end

local function playerPawn()
    for _, c in ipairs(FindAllOf("SwtPlayerController") or {}) do
        if c:IsValid() and c.Player and c.Pawn and c.Pawn:IsValid() then return c.Pawn end
    end
end

local function runAway(prey, why, from)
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
        local c = from or (cat and cat:K2_GetActorLocation()) or p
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

-- prey caught by someone else (a clanmate out hunting - WaCa Clan Life's jobs): gone at once, as a catch
local function taken(prey, by)
    if not (prey and prey:IsValid()) then return end
    local id = pathOf(prey)
    if gone[id] then return end
    gone[id] = true
    pcall(function()
        prey:SetActorHiddenInGame(true)
        prey:SetActorEnableCollision(false)
        pcall(function() prey.BP_AdventureWidgetComponent:SetVisibility(false, true) end)
        pcall(function() prey.BP_ExplorationMarker_WidgetComponent:SetVisibility(false, true) end)
    end)
    log("prey: %s caught by %s", prey:GetFName():ToString(), tostring(by))
end

function Peace.Init(c)
    WaCa, log = c.WaCa, c.log
    -- (other mods - a clanmate's hunt: WaCa.Emit("PreyTaken", <prey path>, <who>) / ("PreyScare", <prey path>, x, y) -
    -- caught and gone / it bolts away from x, y and is gone. Any prey kind: a clanmate's catch isn't the player's fight)
    WaCa.On("PreyTaken", function(path, by)
        ExecuteInGameThread(function() pcall(taken, StaticFindObject(tostring(path)), by) end)
    end)
    WaCa.On("PreyScare", function(path, x, y)
        ExecuteInGameThread(function()
            local prey = StaticFindObject(tostring(path))
            local kind
            pcall(function() kind = prey.CharacterType end)
            local was = listed[kind]
            listed[kind] = true                                        -- (any kind bolts from a clanmate)
            pcall(runAway, prey, "a clanmate's pounce", { X = tonumber(x) or 0, Y = tonumber(y) or 0 })
            listed[kind] = was
        end)
    end)
    local ini = WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    local p = ini["Prey"] or {}
    local list = p.NoFight
    if list == nil then list = "Mice, Squirrel, Rabbit, Bird" end
    cfg.distance = tonumber(p.RunDistance or "") or cfg.distance
    cfg.seconds = tonumber(p.FleeSeconds or "") or cfg.seconds
    cfg.sight = p.SightDuringPounce == "1"
    cfg.sightType = tonumber(p.SightType or "") or cfg.sightType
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
    local pounce, pounceAt, loud = nil, 0, 0
    local spotted
    -- WHAT STARTED A FIGHT (operator 2026-11-27: a caught mouse and a missed bird both went into a fight; both logged
    -- 'runs off (it noticed your cat)' 0.3 s before the roll - the game's own detection, handled by us only AFTER the
    -- game, mid-pounce). When a combat screen opens: the last prey that detected your cat, how long ago, during a
    -- pounce or not - so the next log names the trigger.
    local lastDetect, lastLeap = nil, -100
    -- THE LEAP (Core's HuntPounce, started "0") to its landing (HuntLanded): a detection then is too late to react to -
    -- the landing decides (operator 2026-11-27: "no animal can react in 0.3 secs"). Core drops the game's own reaction
    -- in that window too; here our run-away is held back.
    local leaping = {}               -- prey path -> the leap's time
    WaCa.On("HuntPounce", function(_, preyName, started)
        lastLeap = WaCa.Now()
        if started == "0" then leaping[(tostring(preyName):gsub("^%S+ ", ""))] = WaCa.Now() end
    end)
    WaCa.On("HuntLanded", function(_, preyName) leaping[(tostring(preyName):gsub("^%S+ ", ""))] = nil end)
    WaCa.On("HuntSequenceEnd", function(_, preyName) leaping[(tostring(preyName):gsub("^%S+ ", ""))] = nil end)
    WaCa.On("ScreenShown", function(screen)
        local ok, name = pcall(function() return screen:GetClass():GetFName():ToString() end)
        if not (ok and name == "WBP_GuiPopupCombat_C") then return end
        if lastDetect and WaCa.Now() - lastDetect.at < 10 then
            log("prey: A FIGHT STARTED %.1f s after %s detected your cat (%s; the last leap %.1f s before the detection)",
                WaCa.Now() - lastDetect.at, lastDetect.name, lastDetect.pounce and "during a pounce walk" or "no pounce walk",
                lastDetect.at - lastLeap)
        else
            log("prey: a fight started (no prey detected your cat in the 10 s before)")
        end
    end)
    WaCa.On("WaCaPreyDetected", function(prey, who)
        local cat = playerPawn()
        if not (cat and who and who.IsValid and who:IsValid() and who:GetAddress() == cat:GetAddress()) then return end
        pcall(function()
            lastDetect = { at = WaCa.Now(), name = prey:GetFName():ToString(), pounce = pounce ~= nil }
        end)
        local at = prey and prey:IsValid() and leaping[pathOf(prey)]
        if at and WaCa.Now() - at < 5 then
            log("prey: %s noticed your cat mid-leap - too late to react, the landing decides", prey:GetFName():ToString())
            return
        end
        if pounce and prey and prey:IsValid() and pathOf(prey) == pounce then
            pounce = nil
            spotted(prey, "it saw your cat coming during the pounce")
            return
        end
        runAway(prey, "it noticed your cat")
    end)
    -- THE POUNCE WALK: from the pounce key (the game's Player_Pounce, with your cat in a prey's pounce range) to the
    -- leap (Core's HuntPounce, started = 0)
    -- (a key press the game didn't turn into a pounce - out of reach, facing away - lapses: a pounce walk takes a few
    -- seconds; VM 2026-10-30)
    local function pounceOn() if pounce and WaCa.Now() - pounceAt > 20 then pounce = nil end return pounce end
    local PLAYER_POUNCE = 72
    function spotted(prey, why)
        if not (prey and prey:IsValid()) then return end
        WaCa.Command("HuntFail|" .. prey:GetFullName())
        runAway(prey, why)
    end
    -- SIGHT DURING THE WALK (operator 2026-10-30, "ideally also sight"): the game turns its detection off for the walk
    -- (the prey's Hunted branch has no detection service); WaCa Core runs the game's own detection pass on the prey
    -- every 0.25 s till the leap - the same rules (sight, sound, its cone), so a quiet approach from behind stays a
    -- catch. Seen = the game's own OnCharacterDetected fires (handled above).
    local detectService
    local function watchWalk(path)
        if not WaCaNative_HuntDetect then return end
        local loggedSet = false
        local function step()
            if pounce ~= path then return end
            local prey = StaticFindObject(path)
            local cat = playerPawn()
            if not (prey and prey:IsValid() and cat) then return end
            if not (detectService and detectService:IsValid()) then detectService = FindFirstOf("BTService_DetectionTask") end
            local comp = prey.ExplorationDetectionComponent
            if not (detectService and comp and comp:IsValid()) then return end
            WaCaNative_HuntDetect(detectService:GetAddress(), comp:GetAddress(), cfg.sightType)
            local seen = false
            pcall(function()
                local set = comp.DetectedCharacters
                for i = 1, #set do
                    local a = set[i]
                    if a and a:IsValid() and a:GetAddress() == cat:GetAddress() then seen = true end
                end
            end)
            -- (in the component's set is not "noticed": it lists the cats in range - every quiet pounce from behind failed
            -- on it, VM 2026-10-30; the game's decision is its OnCharacterDetected, handled above)
            if seen and not loggedSet then
                loggedSet = true
                log("prey: %s has your cat in its detection set (not noticed yet)", prey:GetFName():ToString())
            end
            ExecuteInGameThreadWithDelay(250, step)
        end
        ExecuteInGameThreadWithDelay(250, step)
    end
    WaCa.Watch("OnListenCommand", "/Script/SwtEngine.SwtScreen", "WaCaPeacePounce", "pre", "Command")
    WaCa.On("WaCaPeacePounce", function(_, command)
        if tonumber(command) ~= PLAYER_POUNCE or pounceOn() then return end
        local cat = playerPawn()
        if not cat then return end
        for _, comp in ipairs(FindAllOf("SwtAdventurePreyComponent") or {}) do
            local prey
            pcall(function()
                local list = comp.ActorsInPounceRange
                for i = 1, #list do
                    local a = list[i]
                    if a and a:IsValid() and a:GetAddress() == cat:GetAddress() then prey = comp:GetOwner() end
                end
            end)
            -- (the key reaches every screen - the HUD, its overlay, the controller: one pounce per prey; a prey that ran
            -- is gone)
            if prey and prey:IsValid() and listed[prey.CharacterType] and not gone[pathOf(prey)] then
                pounce, pounceAt = pathOf(prey), WaCa.Now()
                log("prey: the pounce on %s starts%s", prey:GetFName():ToString(), loud > 0 and " - on loud ground" or "")
                if loud > 0 then spotted(prey, "it heard your cat on loud ground as the pounce began") pounce = nil return end
                if cfg.sight then watchWalk(pounce) end
                return
            end
        end
    end)
    WaCa.On("HuntPounce", function(_, preyName, started)
        if started == "0" then pounce = nil end
    end)
    -- the game's loud ground (its Loud movement areas, flag 32 - areas.cpp's AreaOverlap): the cat on it now
    local inside = {}
    WaCa.On("AreaOverlap", function(_, area, other, entering, flag)
        if (tonumber(flag) or 0) & 32 == 0 then return end
        local cat = playerPawn()
        if not (cat and other == cat:GetFullName()) then return end
        local now = entering == "1"
        if now == (inside[area] or false) then return end
        inside[area] = now
        loud = math.max(0, loud + (now and 1 or -1))
        if now and pounceOn() then
            local prey = StaticFindObject(pounce)
            pounce = nil
            spotted(prey, "your cat stepped onto loud ground during the pounce")
        end
    end)
    WaCa.On("ScreenShown", function(screen)
        if not screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then return end
        for _, area in ipairs(FindAllOf("SwtAdventureMovementModifierArea") or {}) do
            if area:IsValid() then
                if WaCaNative_HookAreas then WaCaNative_HookAreas(area:GetAddress()) end
                break
            end
        end
    end)
    -- a pounce that missed: gone
    WaCa.On("HuntMissed", function(_, preyName)
        local prey = StaticFindObject((tostring(preyName):gsub("^%S+ ", "")))
        if pounce and prey and prey:IsValid() and pathOf(prey) == pounce then pounce = nil end
        runAway(prey, "the pounce missed")
    end)
    -- (a new world: the creatures there are new)
    WaCa.On("ScreenShown", function(screen)
        if screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then gone = {} end
    end)
end

-- POUNCE FROM JUMP RANGE ([Prey] PounceFromJumpRange = 1; operator 2026-10-30, an alternative): the game takes your cat
-- over from its pounce range (the prey component's sphere, 4 m) and walks it to the jump (SneakAttackWalkOffset, 2 m) -
-- and during that walk the prey's detection is off. With this on, the pounce range is the jump range: you sneak the
-- last metres yourself, the game's own detection running all the way.
local shrunk = {}                   -- prey component path -> true
local function shrinkPounceRange()
    local n = 0
    for _, comp in ipairs(FindAllOf("SwtAdventurePreyComponent") or {}) do
        pcall(function()
            if not comp:IsValid() then return end
            local id = pathOf(comp)
            if shrunk[id] then return end
            local jump = comp.SneakAttackWalkOffset
            if not (jump and jump > 0) then return end
            comp:SetSphereRadius(jump + 20, true)
            shrunk[id] = true
            n = n + 1
        end)
    end
    if n > 0 then log("prey: %d prey can be pounced on from jump range only", n) end
end

function Peace.InitPounceRange(c)
    local ini = c.WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    if ((ini["Prey"] or {}).PounceFromJumpRange or "0") ~= "1" then return end
    log = log or c.log
    local pending = false
    local function soon()
        if pending then return end
        pending = true
        ExecuteInGameThreadWithDelay(2000, function() pending = false pcall(shrinkPounceRange) end)
    end
    c.WaCa.On("ScreenShown", function(screen)
        if screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then shrunk = {} soon() end
    end)
    -- (prey near the cat get their marker built then - new creatures have come)
    c.WaCa.Watch("Construct", "/Game/Art/UXD/Blueprints/Controls/gui_actor_widgets/WBP_GuiLevelWarning.WBP_GuiLevelWarning_C",
        "WaCaPounceRangePrey", "post")
    c.WaCa.On("WaCaPounceRangePrey", soon)
    soon()
end

return Peace
