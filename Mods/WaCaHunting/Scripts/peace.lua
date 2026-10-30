-- Small prey doesn't start fights (operator 2026-10-30: "field mouse is still fighting back when hunting"; 2026-10-27:
-- "catch = instant on touch; rats stay hostile"). A prey creature that notices your cat charges it, and touching it
-- starts the game's fight (ASwtAdventureCharacter::OnEncounterOverlap - its encounter capsule's collision off didn't
-- stop it, VM 2026-10-30). WaCa Core's native side drops that call for the kinds in config/hunting.ini [Prey] NoFight
-- (game names - each covers its Weak* variant): touching such prey starts nothing; the catch is the game's pounce (with
-- WaCa's chance). Rats and everything not listed fight as the game has it. WaCaNative.log: "[prey] ... - no fight".
local Peace = {}

function Peace.Init(c)
    local WaCa, log = c.WaCa, c.log
    local ini = WaCa.ReadIni(c.modDir .. "/config/hunting.ini") or {}
    local list = (ini["Prey"] or {}).NoFight
    if list == nil then list = "Mice, Squirrel, Rabbit, Bird" end
    local kinds = {}
    for k in tostring(list):gmatch("[^,%s]+") do kinds[k] = true end
    -- the kinds' values in the game's ESwtQuestCharacterType (WeakMice counts as Mice)
    local values = {}
    pcall(function()
        StaticFindObject("/Script/SwtQuest.ESwtQuestCharacterType"):ForEachName(function(n, v)
            local name = n:ToString():gsub("^.*::", ""):gsub("^Weak", "")
            if kinds[name] then values[#values + 1] = tostring(v) end
        end)
    end)
    if not WaCa.Command("PreyPeace|" .. table.concat(values, ",")) then
        log("prey: WaCa Core is too old for small prey without fights")
        return
    end
    log("prey: no fights on touch for %s (%d kinds)", list ~= "" and list or "none", #values)
end

return Peace
