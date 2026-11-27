-- Hunting (tickets.md 9, hunting rework).
-- Hunting by chance (operator 2026-10-27): the game's prey instakill no longer always works - the moment the cat lands
-- on the prey is rolled natively (hunt.cpp): chance = the cat's base chance by rank x the prey's factor by its kind,
-- never above 100% - critical miss. config/hunting.ini [Chance]: On, critical miss, per-rank chances, per-prey
-- factors (by the game's own prey kind names, ESwtQuestCharacterType - resolved from the enum, never copied).
-- Prey flee (EXPERIMENTAL, off): pounce prey that notices your cat runs away (prey.cpp) - not the open world's prey.
local Hunting = {}

local WaCa, log, modDir
local cfg = { flee = false, distance = 2500, speed = 1.0 }
local chance = { on = false, critMiss = 5, ranks = {}, factors = {}, kinds = {}, rank = nil, ifUnknown = nil, exp = true,
                 world = 1, labelRange = 1500 }      -- world: the season's x the weather's factor (weather.lua WorldFactors)
-- the cat's specialisation (config/roles.ini, tickets.md 13): active from MinRank on
local role = { name = nil, minRank = "Warrior", roles = {}, active = nil, ask = true, question = nil, order = {} }
-- tiredness (exhaustion.lua TiredFactors): x hunting chance, x damage dealt
local tiredHunt, tiredDamage = 1, 1
local hooked, huntHooked = false, false
local rollLive = false            -- Core's landing hook took: the roll really runs (labels only then)
local boosted = {}               -- prey -> its speed was raised once

local function pathOf(fullName) return (tostring(fullName):gsub("^%S+ ", "")) end

local function flee(preyName, catName)
    local prey, cat = StaticFindObject(pathOf(preyName)), StaticFindObject(pathOf(catName))
    if not (prey and prey:IsValid() and cat and cat:IsValid()) then return end
    local ok, err = pcall(function()
        local p, c = prey:K2_GetActorLocation(), cat:K2_GetActorLocation()
        local dx, dy = p.X - c.X, p.Y - c.Y
        local len = math.sqrt(dx * dx + dy * dy)
        if len < 1 then dx, dy, len = 1, 0, 1 end
        local to = { X = p.X + dx / len * cfg.distance, Y = p.Y + dy / len * cfg.distance, Z = p.Z }
        local id = prey:GetFullName()
        if cfg.speed ~= 1.0 and not boosted[id] then
            boosted[id] = true
            local move = WaCa.Live(prey.CharacterMovement)
            if move then move.MaxWalkSpeed = move.MaxWalkSpeed * cfg.speed end
        end
        local controller = WaCa.Live(prey:GetController())
        if not controller then return end
        StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToLocation(controller, to)
        log("prey: %s flees from %s (%.0f units away)", prey:GetFName():ToString(), cat:GetFName():ToString(), cfg.distance)
    end)
    if not ok then log("prey: flee failed (%s)", tostring(err)) end
end

-- the game's prey kinds by name -> value (the enum itself, so new kinds need no change here)
local function preyKinds()
    local kinds = {}
    pcall(function()
        StaticFindObject("/Script/SwtQuest.ESwtQuestCharacterType"):ForEachName(function(name, value)
            kinds[(name:ToString():gsub("^.*::", ""))] = value
        end)
    end)
    return kinds
end

-- the rank names the game uses (ECharacterRank) -> value
local function rankValues()
    local ranks = {}
    pcall(function()
        StaticFindObject("/Script/SwtQuest.ECharacterRank"):ForEachName(function(name, value)
            ranks[(name:ToString():gsub("^.*::", ""))] = value
        end)
    end)
    return ranks
end

-- the rolled kinds as "value=factor,...": [Chance] PreyKinds (each also covers its Weak* variant), factor from
-- [PreyFactor] (a Weak* variant takes its kind's unless named itself), else 1.0. Unlisted kinds (cats: the game's
-- sneak attack) are never rolled.
local function factorList()
    local out = {}
    for name, value in pairs(preyKinds()) do
        local base = name:gsub("^Weak", "")
        if chance.kinds[name] or chance.kinds[base] then
            table.insert(out, value .. "=" .. (chance.factors[name] or chance.factors[base] or 1.0))
        end
    end
    return table.concat(out, ",")
end

-- the cat's base chance now: its rank's x the season and weather (nil while the rank isn't known)
local function roleOf(key)
    local r = role.active and role.roles[role.active]
    return (r and r[key]) or 1
end

local function baseChance()
    local base = chance.ranks[chance.rank or chance.ifUnknown or ""]
    return base and base * chance.world * roleOf("hunt") * tiredHunt
end

-- seconds after loud ground the prey still hears the cat (a Tracker moves quieter)

-- the specialisation applies once the cat's rank reaches MinRank (ranks by the game's own order, ECharacterRank)
-- combat: damage your cat deals / takes in the game's fights (combat.cpp) - the role's x tiredness
local function sendCombat()
    WaCa.Command(string.format("CombatScale|%s|%s", tostring(roleOf("combat") * tiredDamage), tostring(roleOf("guard"))))
end

local function updateRole()
    local ranks = rankValues()
    local now = role.name and chance.rank and ranks[chance.rank] and ranks[role.minRank]
        and ranks[chance.rank] >= ranks[role.minRank] and role.name or nil
    if now == role.active then return end
    role.active = now
    if now then
        -- (each factor in words too: Guard is the damage TAKEN - lower is better - and a pack's "a better guard" Scout
        -- with Guard = 1.2 took a fifth MORE damage; the line said "taken x1.20" and nothing more. Library pre-work
        -- 2026-11-03)
        local function words(f, better)
            if math.abs(f - 1) < 0.005 then return "as before" end
            local pct = math.floor(math.abs(f - 1) * 100 + 0.5)
            return string.format("%d%% %s", pct, (f > 1) == better and "better" or "worse")
        end
        log("hunting: your cat is a %s now - hunting x%.2f (%s), fishing x%.2f (%s), damage dealt x%.2f (%s), damage taken x%.2f (%s)",
            now, roleOf("hunt"), words(roleOf("hunt"), true), roleOf("fish"), words(roleOf("fish"), true),
            roleOf("combat"), words(roleOf("combat"), true), roleOf("guard"), words(roleOf("guard"), false))
    end
    WaCa.Emit("RoleFactors", roleOf("hunt"), roleOf("fish"))
    sendCombat()
end

local function sendChance()
    local base = baseChance()
    local on = chance.on and base ~= nil
    WaCa.Command(string.format("HuntRoll|%s|%s|%s|%s", on and "1" or "0", tostring(base or 100), tostring(chance.critMiss),
        factorList()))
    if chance.on and not base then log("hunting: the cat's rank isn't known yet - every hunt works as in the game") end
end

-- The chance on screen (operator 2026-10-27): under the game's instakill icon over a prey - the icon is the
-- CanvasEnemyInstaKill of the prey's level-warning widget (WBP_GuiLevelWarning, inside the widget its widget
-- component shows), so a text added INTO that canvas shows exactly when the icon does. Same number the roll uses.
local function chanceFor(kindValue)
    local base = baseChance()
    if not base then return nil end
    local factor
    for name, value in pairs(preyKinds()) do
        if value == kindValue then
            local b = name:gsub("^Weak", "")
            if chance.kinds[name] or chance.kinds[b] then factor = chance.factors[name] or chance.factors[b] or 1.0 end
        end
    end
    if not factor then return nil end
    return math.min(base * factor, 100 - chance.critMiss)
end

local widgetClass, canvasClass
-- where the chance goes: the prey's own widget container (the game's icons over it - the alert "!", the level
-- warning), right under the level warning - shown whenever the game shows that prey's icons. (It used to sit inside
-- the insta-kill paw, which the game only shows for prey low enough to kill outright: a level-11 cat by level-13 field
-- mice never saw a chance - VM 2026-10-29.) Returns the canvas and the level warning to sit under.
local function chanceCanvas(character)
    widgetClass = widgetClass or StaticFindObject("/Script/UMG.WidgetComponent")
    canvasClass = canvasClass or StaticFindObject("/Script/UMG.CanvasPanel")
    local comps = character:K2_GetComponentsByClass(widgetClass)
    for i = 1, #comps do
        local ok, canvas, lw = pcall(function()
            local uw = comps[i]:get().Widget
            local warning = uw and uw:IsValid() and uw.mcGuiLevelWarning
            if not (warning and warning:IsValid()) then return nil end
            local root = uw.WidgetTree.RootWidget
            if root and root:IsValid() and canvasClass and root:IsA(canvasClass) then return root, warning end
            return nil
        end)
        if ok and canvas then return canvas, lw end
    end
end

local function instaKillCanvas(character)
    widgetClass = widgetClass or StaticFindObject("/Script/UMG.WidgetComponent")
    local comps = character:K2_GetComponentsByClass(widgetClass)       -- (elements: RemoteUnrealParam - :get())
    for i = 1, #comps do
        local ok, canvas = pcall(function()
            local uw = comps[i]:get().Widget
            local lw = uw and uw:IsValid() and uw.mcGuiLevelWarning
            if not (lw and lw:IsValid()) then return nil end
            local tree = WaCa.Live(lw.WidgetTree)
            if not tree then return nil end
            local c = StaticFindObject(tree:GetFullName():gsub("^%S+ ", "") .. ".CanvasEnemyInstaKill")
            return c and c:IsValid() and c or nil
        end)
        if ok and canvas then return canvas end
    end
end

-- the labels made: { label path, prey path } - each shown only while its prey is near your cat (LabelRange): the
-- prey's icon container counts as shown at any distance, so every prey in view carried its number - a row of tiny
-- percentages along the horizon (VM 2026-10-29)
local labels = {}
function Hunting.LabelPrey()
    -- (no number over prey unless the roll really runs: with the hook missing on a game build the label promised a
    -- chance while every pounce was the game's own - operator 2026-11-27, 22% over a mouse that then fought)
    if not (chance.on and rollLive) then return end
    local n = 0
    for _, ch in ipairs(FindAllOf("BP_Exploration_Character_Base_C") or {}) do
        pcall(function()
            if not ch:IsValid() then return end
            local pct = chanceFor(ch.CharacterType)
            if not pct then return end
            local canvas, warning = chanceCanvas(ch)
            local under = true
            if not canvas then canvas, under = instaKillCanvas(ch), false end
            if not canvas then return end
            local tree = canvas:GetOuter()
            local label = StaticFindObject(tree:GetFullName():gsub("^%S+ ", "") .. ".WaCaHuntChance")
            if not (label and label:IsValid()) then
                label = StaticConstructObject(StaticFindObject("/Script/UMG.TextBlock"), tree, FName("WaCaHuntChance"))
                local slot = canvas:AddChildToCanvas(label)
                if under and warning then
                    -- (under the level warning: the same anchors, just below it)
                    local ws = warning.Slot
                    local a, al, pos, size = ws:GetAnchors(), ws:GetAlignment(), ws:GetPosition(), ws:GetSize()
                    slot:SetAnchors({ Minimum = { X = a.Minimum.X, Y = a.Minimum.Y }, Maximum = { X = a.Maximum.X, Y = a.Maximum.Y } })
                    slot:SetAlignment({ X = 0.5, Y = 0 })
                    slot:SetPosition({ X = pos.X + size.X * (0.5 - al.X), Y = pos.Y + size.Y * (1 - al.Y) + 4 })
                else
                    slot:SetAnchors({ Minimum = { X = 0.5, Y = 1 }, Maximum = { X = 0.5, Y = 1 } })
                    slot:SetAlignment({ X = 0.5, Y = 0 })
                    slot:SetPosition({ X = 0, Y = 4 })
                end
                slot:SetAutoSize(true)
                pcall(function() label:SetJustification(1) end)            -- centre
            end
            label:SetText(FText(string.format("%d%%", math.floor(pct + 0.5))))
            local lp = label:GetFullName():gsub("^%S+ ", "")
            local known = false
            for _, e in ipairs(labels) do if e.label == lp then known = true end end
            if not known then labels[#labels + 1] = { label = lp, prey = (ch:GetFullName():gsub("^%S+ ", "")) } end
            n = n + 1
        end)
    end
    if n > 0 then log("hunting: success chance shown on %d prey", n) end
end

-- EXP for a catch: what a fight against that prey gives - the game's own combat EXP table (the NonAsset CSV
-- CombatBaseExperience, rows by prey kind name), as the tuning manager loaded it (read natively, hunt.cpp), added the
-- way the game adds EXP (native, level-ups included)
local function experienceFor(kindName)
    local tm = FindFirstOf("WrcTuningManager")
    if not (tm and tm:IsValid()) or not WaCaNative_CombatExperience then return nil end
    local amount = WaCaNative_CombatExperience(tm:GetAddress(), kindName)
    return amount >= 0 and amount or nil
end

function Hunting.GrantExperience(kindValue)
    local kindName
    for name, value in pairs(preyKinds()) do
        if value == kindValue then kindName = name end
    end
    local amount = kindName and experienceFor(kindName)
    if not amount then
        log("hunting: no EXP for prey kind %s (the combat EXP table %s)", tostring(kindName or kindValue),
            "has no row for it or isn't loaded - WaCaNative.log says which")
        return
    end
    local ok, granted = pcall(function()
        for _, c in ipairs(FindAllOf("SwtPlayerController") or {}) do
            if c:IsValid() and c.Player and c.PlayerState and c.PlayerState:IsValid() then
                return WaCaNative_AddExperience(c.PlayerState.LevelComponent:GetAddress(), amount)
            end
        end
        return false
    end)
    log("hunting: +%d EXP for the %s (%s)", amount, kindName, ok and granted and "granted" or ("not granted: " .. tostring(granted)))
end

-- the cat's rank: the player state's OnRankChanged(newRank)
-- A STORY GIVES YOUR CAT ITS ROLE (library exercise 2026-11-02: the role was one line of roles.ini for every save -
-- a story couldn't make your cat the clan's herbalist): WaCa.Emit("SetSpecialisation", "<Name>") - from a story step,
-- Emit: SetSpecialisation = Herbalist - sets this save's role, kept in WrcGame.<slot>.WaCaHunting.ini; "" = back to
-- roles.ini's. A save's own role beats roles.ini's Role.
local roleSlot
local iniRole
local askRoleSoon  -- (defined below; loadSaveRole called a nil global - nobody was asked on a load, 2026-11-04)
local function saveRoleFile() return WaCa.SlotFile("WaCaHunting") end
local function loadSaveRole()
    local slot = WaCa.CurrentSlot()
    if not slot or roleSlot == slot then return end
    roleSlot = slot
    local own = ((WaCa.ReadIni(saveRoleFile() or "") or {})["Specialisation"] or {}).Role
    role.name = (own and own ~= "" and role.roles[own]) and own or iniRole
    if own and own ~= "" then log("hunting: this save's role: %s", own) end
    askRoleSoon()
end
-- THE PLAYER CHOOSES (tickets.md 13 "choosing the role in game", 2026-11-02 - with Clan Life's Choice step): when the
-- cat reaches MinRank and neither roles.ini's Role nor this save names one, a Clan Life scene asks which role it takes
-- (roles.ini [Specialisation] Ask = 0 turns it off; Question = the text; a [Role.<Name>] Label = its answer's words;
-- the first four roles in the file's order). The answer sets the save's role as SetSpecialisation does. Without Clan
-- Life nobody asks - SetSpecialisation from a story still works.
local asked = {}
local function askRole()
    local slot = WaCa.CurrentSlot()
    if not (role.ask and slot) or asked[slot] or role.name then return end
    local ranks = rankValues()
    if not (chance.rank and ranks[chance.rank] and ranks[role.minRank] and ranks[chance.rank] >= ranks[role.minRank]) then
        return
    end
    local names, labels = {}, {}
    for _, name in ipairs(role.order) do
        if #names < 4 and role.roles[name] then
            names[#names + 1] = name
            labels[#labels + 1] = (tostring(role.roles[name].label or name):gsub("[|;]", ","))
        end
    end
    if #names < 2 then return end
    asked[slot] = true
    local steps = { "Choice: HuntingRole = " .. tostring(role.question):gsub("[|;]", ",") .. "; " .. table.concat(labels, "; ") }
    for i, name in ipairs(names) do
        steps[#steps + 1] = "If: HuntingRole = " .. i
        steps[#steps + 1] = "Emit: SetSpecialisation = " .. name
        steps[#steps + 1] = "EndIf"
    end
    log("hunting: your cat is %s - asking which role it takes (%s)", chance.rank, table.concat(names, ", "))
    WaCa.Emit("PlayScene", table.concat(steps, "|"))
end
function askRoleSoon()
    -- (a moment after a load / a promotion: the world and the promotion's own scenes first)
    ExecuteInGameThreadWithDelay(8000, function() pcall(askRole) end)
end

function Hunting.SetSpecialisation(name, why)
    name = tostring(name or ""):match("^%s*(.-)%s*$")
    if name ~= "" and not role.roles[name] then
        local known = {}
        for k in pairs(role.roles) do known[#known + 1] = k end
        table.sort(known)
        log("hunting: no role %s (roles.ini / a pack's content/roles.ini know: %s)", name, table.concat(known, ", "))
        return false
    end
    role.name = name ~= "" and name or iniRole
    local path = saveRoleFile()
    if path then
        WaCa.WriteIni(path, { Specialisation = { Role = name, __order = { "Role" } }, __order = { "Specialisation" } },
            "; WaCa Hunting - this save's own specialisation (set by a story)")
    end
    log("hunting: your cat's role is %s now (%s)", tostring(role.name or "none"), why or "set")
    updateRole()
    sendChance()
    return true
end

function Hunting.SetRank(value)
    for name, v in pairs(rankValues()) do
        if v == value then
            if chance.rank ~= name then log("hunting: the cat is %s now", name) end
            chance.rank = name
        end
    end
    updateRole()
    sendChance()
    pcall(Hunting.LabelPrey)
    askRoleSoon()
end

function Hunting.Init(c)
    WaCa, log, modDir = c.WaCa, c.log, c.modDir
    local ini = WaCa.ReadIni(modDir .. "/config/hunting.ini") or {}
    local p = ini["Prey"] or {}
    cfg.flee = (p.Flee or "0") == "1"
    cfg.distance = tonumber(p.FleeDistance or "") or cfg.distance
    cfg.speed = tonumber(p.FleeSpeed or "") or cfg.speed
    WaCa.Command("PreyFlee|" .. (cfg.flee and "1" or "0") .. "|" .. (p.ExcludeTags or ""))
    if cfg.flee then
        -- the reaction is hooked from a live creature of each class (its vtable): the hunting kind (WrcPouncePrey) AND the
        -- field creatures (WrcRoamingEnemy - a field mouse or bird is one: operator log 2026-11-27). Hooked only from a
        -- NEW WrcPouncePrey before, so with the world's prey already there it never was - every detection ran the game's
        -- charge into a fight. Now: the ones already in the world once the HUD is up, and any that spawn later (Core
        -- hooks each implementation once; only the NoFight kinds lose the charge, rats keep it).
        local CLASSES = { "WrcPouncePrey", "WrcRoamingEnemy" }
        local hookedClass = {}
        local function hookPrey(prey, cls, why)
            if hookedClass[cls] or not (prey and prey:IsValid() and WaCaNative_HookPrey) then return end
            hookedClass[cls] = true
            hooked = true
            log("prey: detection reaction of %s hooked (%s): %s", cls, why, tostring(WaCaNative_HookPrey(prey:GetAddress())))
        end
        local function hookLive(why)
            for _, cls in ipairs(CLASSES) do
                if not hookedClass[cls] then
                    for _, a in ipairs(FindAllOf(cls) or {}) do
                        if a:IsValid() then hookPrey(a, cls, why) break end
                    end
                end
            end
        end
        for _, cls in ipairs(CLASSES) do
            local event = "WaCaPreySpawned" .. cls
            WaCa.Watch("ReceiveBeginPlay", "/Script/Wrc." .. cls, event, "post")
            WaCa.On(event, function(prey) hookPrey(prey, cls, "a new one") end)
        end
        WaCa.On("ScreenShown", function(screen)
            local ok, hud = pcall(function() return screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") ~= nil end)
            if ok and hud then hookLive("in the world") end
        end)
        hookLive("in the world")
        WaCa.On("PreyFlee", function(_, preyName, catName) flee(preyName, catName) end)
    end

    local ch = ini["Chance"] or {}
    chance.on = (ch.On or "0") == "1"
    chance.critMiss = tonumber(ch.CriticalMiss or "") or chance.critMiss
    chance.labelRange = (tonumber(ch.LabelRange or "") or 15) * 100
    if (ch.RankIfUnknown or "") ~= "" then chance.ifUnknown = ch.RankIfUnknown end
    for kind in (ch.PreyKinds or ""):gmatch("[^,%s]+") do chance.kinds[kind] = true end
    chance.exp = (ch.Experience or "1") ~= "0"
    for name, v in pairs(ini["RankChance"] or {}) do
        if name ~= "__order" and tonumber(v) then chance.ranks[name] = tonumber(v) end
    end
    for name, v in pairs(ini["PreyFactor"] or {}) do
        if name ~= "__order" and tonumber(v) then chance.factors[name] = tonumber(v) end
    end
    -- the specialisation (roles.ini - and a story pack's content/roles.ini: its own [Role.<Name>]s)
    local roles = WaCa.ReadContent(modDir .. "/config/roles.ini", "roles") or {}
    local sp = roles["Specialisation"] or {}
    role.name = (sp.Role or "") ~= "" and sp.Role or nil
    role.minRank = (sp.MinRank or "") ~= "" and sp.MinRank or role.minRank
    role.ask = (sp.Ask or "1") ~= "0"
    role.question = (sp.Question or "") ~= "" and sp.Question or "Your mentor asks what kind of warrior you mean to be."
    for section, sec in pairs(roles) do
        local name = type(sec) == "table" and section:match("^Role%.(.+)$")
        if name then
            role.roles[name] = { hunt = tonumber(sec.Hunt or ""), fish = tonumber(sec.Fish or ""),
                                 combat = tonumber(sec.Combat or ""), guard = tonumber(sec.Guard or ""),
                                 label = (sec.Label or "") ~= "" and sec.Label or nil }
            -- (a key it doesn't know, or a factor that isn't a number, is named - a pack's [Role.Scout] with "Hnut = 1.2"
            -- or "Hunt = high" was a role that changed nothing, without a word; library pre-work 2026-11-03)
            local KNOWN = { Hunt = true, Fish = true, Combat = true, Guard = true, Label = true }
            for _, k in ipairs(sec.__order or {}) do
                if not KNOWN[k] and not tostring(k):match("^__") then
                    local near
                    for known in pairs(KNOWN) do
                        local a2, b2 = k:lower(), known:lower()
                        if #a2 == #b2 or math.abs(#a2 - #b2) == 1 then
                            local same = 0
                            for i = 1, math.min(#a2, #b2) do if a2:sub(i, i) == b2:sub(i, i) then same = same + 1 end end
                            local sorted1, sorted2 = {}, {}
                            for c in a2:gmatch(".") do sorted1[#sorted1 + 1] = c end
                            for c in b2:gmatch(".") do sorted2[#sorted2 + 1] = c end
                            table.sort(sorted1) table.sort(sorted2)
                            if same >= #b2 - 2 or table.concat(sorted1) == table.concat(sorted2) then near = known end
                        end
                    end
                    log("hunting: [Role.%s] %s isn't a role key (Hunt, Fish, Combat, Guard, Label)%s - left out", name, k,
                        near and (" - did you mean " .. near .. "?") or "")
                elseif k ~= "Label" and KNOWN[k] and not tonumber(sec[k] or "") then
                    log("hunting: [Role.%s] %s = %s isn't a number (a factor: 1 = as now, 1.2 = a fifth better) - left out",
                        name, k, tostring(sec[k]))
                end
            end
        end
    end
    -- (the roles in the file's order - the question's answers; a pack's roles after the mod's)
    for _, section in ipairs(roles.__order or {}) do
        local name = tostring(section):match("^Role%.(.+)$")
        if name and role.roles[name] then role.order[#role.order + 1] = name end
    end
    local inOrder = {}
    for _, n in ipairs(role.order) do inOrder[n] = true end
    local rest = {}
    for n in pairs(role.roles) do if not inOrder[n] then rest[#rest + 1] = n end end
    table.sort(rest)
    for _, n in ipairs(rest) do role.order[#role.order + 1] = n end
    if role.name and not role.roles[role.name] then
        log("hunting: roles.ini Role = %s has no [Role.%s] section - no specialisation", role.name, role.name)
        role.name = nil
    end
    iniRole = role.name
    WaCa.On("SetSpecialisation", function(name) Hunting.SetSpecialisation(name, "a story asked") end)
    WaCa.On("GameSaved", function() loadSaveRole() end)
    ExecuteInGameThreadWithDelay(3000, function() pcall(loadSaveRole) updateRole() end)
    log("hunting: by chance %s (critical miss %s%%, rank if unknown: %s)", chance.on and "on" or "off",
        tostring(chance.critMiss), tostring(chance.ifUnknown or "none"))
    -- (before the chance's own switch: a role's fishing / combat parts need the rank too - with [Chance] On = 0 the
    -- role never became active: library exercise 2026-11-02)
    -- the cat's rank (WaCa.PlayerRank: a promotion seen, else its rank quests done): read on the first save of a
    -- character (the game saves right after loading one), whenever the game saves a new rank (context
    -- "SavePlayerRank") - and once now, for a mod (re)loaded with the world up (it missed that save: no chance, no
    -- labels until the next one - VM 2026-10-29)
    local rankSlot
    ExecuteInGameThreadWithDelay(3000, function()
        if chance.rank or not WaCa.CurrentSlot() then return end
        local ok, rank = pcall(WaCa.PlayerRank)
        if ok and rank then
            rankSlot = WaCa.CurrentSlot()
            Hunting.SetRank(math.floor(rank))
        end
    end)
    WaCa.On("GameSaved", function(_, context)
        local slot = WaCa.CurrentSlot()
        if slot == rankSlot and not tostring(context):find("Rank") then return end
        local rank = WaCa.PlayerRank()
        if rank then
            rankSlot = slot
            Hunting.SetRank(math.floor(rank))
        end
    end)
    if not chance.on then return end
    -- the landing is hooked from the first live prey component (its vtable), once the world is up
    local function hookFrom(component)
        if huntHooked or not (component and component:IsValid()) then return end
        huntHooked = true
        rollLive = (WaCaNative_HookHunt and WaCaNative_HookHunt(component:GetAddress())) == true
        log("hunting: landing hooked: %s", tostring(rollLive))
        if not rollLive then
            log("hunting: HUNTING BY CHANCE CAN'T RUN on this game build (WaCa Core's landing hook didn't take - see " ..
                "WaCaNative.log '[hunt]') - every pounce is the game's own; no chance is shown")
            WaCa.Emit("ShowLine", "WaCa Hunting: hunting by chance doesn't work with this game version yet - pounces are the game's own.")
        end
        sendChance()
    end
    -- (the world's prey exist once the gameplay HUD is up)
    WaCa.On("ScreenShown", function(screen)
        if huntHooked or not screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then return end
        for _, comp in ipairs(FindAllOf("SwtAdventurePreyComponent") or {}) do
            if comp:IsValid() then hookFrom(comp) return end
        end
    end)
    for _, comp in ipairs(FindAllOf("SwtAdventurePreyComponent") or {}) do
        if comp:IsValid() then hookFrom(comp) break end
    end
    -- the chance under the icon: once the world is up, and again whenever new prey markers are built (respawns) -
    -- one pass per burst of them
    local function showNear()
        local pawn
        for _, c in ipairs(FindAllOf("SwtPlayerController") or {}) do
            if c:IsValid() and c.Pawn and c.Pawn:IsValid() then pawn = c.Pawn end
        end
        if not pawn then return end
        local p = pawn:K2_GetActorLocation()
        local keep = {}
        for _, e in ipairs(labels) do
            local label, prey = StaticFindObject(e.label), StaticFindObject(e.prey)
            if label and label:IsValid() and prey and prey:IsValid() then
                keep[#keep + 1] = e
                local q = prey:K2_GetActorLocation()
                local near = (q.X - p.X) ^ 2 + (q.Y - p.Y) ^ 2 <= chance.labelRange ^ 2
                label:SetVisibility(near and 4 or 1)               -- (hit-test invisible / collapsed)
            end
        end
        labels = keep
    end
    local ticks = 0
    local function rangeLoop()
        local ok, err = pcall(showNear)
        ticks = ticks + 1
        if not ok or ticks % 30 == 1 then
            local shownN = 0
            for _, e in ipairs(labels) do
                pcall(function() if StaticFindObject(e.label):IsVisible() then shownN = shownN + 1 end end)
            end
            log("hunting: chance labels - %d tracked, %d shown within %.0f m%s", #labels, shownN, chance.labelRange / 100,
                ok and "" or (" (" .. tostring(err) .. ")"))
        end
        ExecuteInGameThreadWithDelay(1000, rangeLoop)
    end
    ExecuteInGameThreadWithDelay(1000, rangeLoop)
    local labelPending = false
    local function labelSoon()
        if labelPending then return end
        labelPending = true
        ExecuteInGameThreadWithDelay(3000, function()
            labelPending = false
            local ok, err = pcall(Hunting.LabelPrey)
            if not ok then log("hunting: labelling failed (%s)", tostring(err)) end
        end)
    end
    WaCa.On("ScreenShown", function(screen)
        if screen:GetClass():GetFName():ToString():find("^WBP_GuiHudGame") then labelSoon() end
    end)
    WaCa.Watch("Construct", "/Game/Art/UXD/Blueprints/Controls/gui_actor_widgets/WBP_GuiLevelWarning.WBP_GuiLevelWarning_C", "WaCaPreyMarker", "post")
    WaCa.On("WaCaPreyMarker", labelSoon)
    -- (and once now: the mod (re)loaded in the world - its labels are tracked again)
    ExecuteInGameThreadWithDelay(5000, labelSoon)
    -- tiredness (exhaustion.lua): a tired cat hunts and fights worse
    WaCa.On("TiredFactors", function(hunt, damage)
        tiredHunt, tiredDamage = hunt or 1, damage or 1
        log("hunting: tiredness x%.2f hunting, x%.2f damage", tiredHunt, tiredDamage)
        sendChance()
        sendCombat()
        labelSoon()
    end)
    -- seasons / weather (weather.lua): leaf-bare and rain make hunting harder
    WaCa.On("WorldFactors", function(hunt)
        if chance.world == hunt then return end
        chance.world = hunt
        log("hunting: season and weather x%.2f", hunt)
        sendChance()
        labelSoon()
    end)
    -- (no live OnRankChanged hook: UE4SS's native RegisterHook on overlap UFunctions crashed the game - the save's
    -- "SavePlayerRank" above follows every rank change anyway)
    WaCa.On("HuntCaught", function(_, prey, _, kind, pct)
        log("hunting: caught %s (chance %s%%)", pathOf(prey):match("[^.]+$"), pct)
        if chance.exp then Hunting.GrantExperience(tonumber(kind)) end
    end)
    WaCa.On("HuntMissed", function(_, prey, _, kind, pct)
        log("hunting: missed %s (chance %s%%) - it got away", pathOf(prey):match("[^.]+$"), pct)
    end)
end

return Hunting
