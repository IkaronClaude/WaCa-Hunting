-- WaCa Hunting: hunting with skill and chance - prey that hears you and flees, a catch chance instead of a sure thing,
-- scent trails in sense mode, StarClan's guidance to prey, fishing with startled fish and bites by chance, water that
-- slows your cat, and a specialisation for your cat (config/roles.ini). Works alone; with WaCa Clan Life the season,
-- weather and your cat's tiredness change the odds too. Needs WaCa Core.
local VERSION = "0.8.0"
local hasCore, WaCa = pcall(require, "WaCa")    -- (no WaCa Core: its library is missing too)

local modDir = debug.getinfo(1, "S").source:match("^@(.+)[/\\]Scripts[/\\]main%.lua$") or "."
local function log(fmt, ...) print(string.format("[WaCaHunting] " .. fmt .. "\n", ...)) end
log("%s loaded", VERSION)
if not (hasCore and WaCaNative_Command) then
    log("WaCa Core is not installed (or off) - this mod needs it: nothing applied")
    return
end
if not WaCa.Needs("1.0.0", "WaCaHunting") then return end

-- hunting by chance / prey flee (config/hunting.ini)
require("hunting").Init({ WaCa = WaCa, log = log, modDir = modDir })
-- the fresh-kill pile without the game's timed decay (hunting.ini [Pile])
require("pile").Init({ WaCa = WaCa, log = log, modDir = modDir })
-- small prey doesn't start fights when touched (hunting.ini [Prey] NoFight)
require("peace").Init({ WaCa = WaCa, log = log, modDir = modDir })
require("peace").InitPounceRange({ WaCa = WaCa, log = log, modDir = modDir })
-- the wind: prey smells a cat upwind of it (config/hunting.ini [Wind])
require("wind").Init({ WaCa = WaCa, log = log, modDir = modDir })
-- scent trails to prey in sense mode (config/hunting.ini [Scent])
require("scent").Init({ WaCa = WaCa, log = log, modDir = modDir })
-- StarClan's guidance to prey (config/hunting.ini [Guidance])
require("guidance").Init({ WaCa = WaCa, log = log, modDir = modDir })
-- fishing: startled fish, a bite by chance (config/hunting.ini [Fishing])
require("fishing").Init({ WaCa = WaCa, log = log, modDir = modDir })
-- wading: water slows the cat, RiverClan less (config/wading.ini) - through WaCa Core's speed
require("wading").Init({ WaCa = WaCa, log = log, modDir = modDir })

WaCa.Ready()
