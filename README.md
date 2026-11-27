# WaCa Hunting

Hunting with skill and chance in **Warrior Cats: Clans of the Forest**. On by default (since 0.9.0): hunting by chance,
fleeing prey and fishing. The wind, scent trails and StarClan's guidance stay off (experimental). Every switch is in
`config/hunting.ini` (experimental: feedback welcome).

- **Hunting by chance** (`[Chance] On = 1`): the pounce succeeds only by chance - your rank's chance (apprentice 20%,
  warrior 80%, deputy / leader 130%) x the prey's factor (rabbit 0.5), always at least a 5% critical miss; a miss and
  the prey gets away. Only prey is rolled - the sneak attack on cats stays the game's. A catch gives the EXP a fight
  against that prey gives. The chance shows under the game's icons over prey within 15 m (`[Chance] LabelRange`).
- **Small prey runs, it doesn't fight** (on, `[Prey] NoFight = Mice, Squirrel, Rabbit, Bird`): a mouse, squirrel,
  rabbit or bird that notices your cat (the game's own detection - it hears you on loud ground unless you sneak, or
  sees you) runs off and is gone instead of charging you into battle; touching one starts no fight; a pounce that
  misses ends with the prey gone (it bolts as your cat leaps). While the game walks your cat in for the pounce, loud
  ground still gives it away - the prey runs and the leap catches nothing. Rats stay hostile.
  `PounceFromJumpRange = 1`: the pounce only from jump range - you sneak the last metres yourself instead of the game
  walking your cat in.
  Needs WaCa Core 1.0 or newer.
- **No fresh-kill decay** (on, `[Pile] Decay = 0`): the clan's fresh-kill pile no longer runs down on the game's
  timer - hunting fills it; `Decay = 1` keeps the game's.
- **Clanmates hunt the same prey** (with WaCa Clan Life's jobs): a clanmate out hunting goes for the real prey near
  its spot - caught, it's gone (as yours would be); missed, it bolts. Other mods: `WaCa.Emit("PreyTaken", <prey>, <who>)`,
  `WaCa.Emit("PreyScare", <prey>, x, y)`.
- **Everything onto the pile** (on, `[Pile] Deposit = 1`): when you open the pile's screen (talking to the pile's
  cat), every kind of fresh-kill you carry goes on - as much as the pile takes (the game's own limit: it stays under
  full) - done with the screen's own buttons, so the game counts it as yours. `Close = 1` closes the screen after.
- **Prey flee** (`[Prey] Flee = 1`): pounce prey that notices your cat runs away instead of just reacting.
- **The wind** (`[Wind] On = 1`): the wind blows from a direction that turns every few in-game hours (said on screen:
  "The wind blows from the north-west"). Prey that hunts by scent (mice, squirrels, rabbits - not birds) smells your cat
  when it is upwind within 15 m and notices it, as if it had heard it - come at your prey with the wind in your face.
- **Scent trails** (`[Scent] Trails = 1`): in sense mode (Q) a trail of glowing scent puffs (the game's own scent
  effect) leads to the prey the game marks nearby.
- **StarClan's guidance** (`[Guidance] On = 1`): in sense mode the game's quest-guidance trail leads to prey you can't
  see yet; it moves on to new prey every in-game hour and after a catch.
- **Fishing** (`[Fishing] On = 1`): walking up to a fishing spot startles the fish; keep still and they come back and
  bite by chance (RiverClan x1.5).
- **Wading** (on, `config/wading.ini`): the game has no swimming - water slows your cat (shallow / deep), RiverClan
  cats only half as much. Read at each footstep: the floor's type, or - the RiverClan river, terrain under a water
  surface - how far below the water's surface your cat stands (`DeepDepth`, `MinDepth`).
- **Swimming** (on, `wading.ini [Swim]`): in water deeper than 60 cm your cat swims - held just under the surface
  instead of walking on the riverbed, at 0.6 of its walking speed (RiverClan 0.9); back on its feet where the water
  gets shallow or ends, or climbing out onto a bank just ahead (up to `Climb` cm). No paddling animation (the game has none). Other mods hear the `Swim` event.
- **Specialisation** (`config/roles.ini Role = Hunter / Tracker / Fighter`): from a rank on, your cat is better at some
  things and worse at others - Hunter catches more, Tracker fishes better and moves quieter, Fighter hits harder and
  takes less in fights. Add your own roles in the ini - or in a story pack's `content/roles.ini`. A story can give
  your cat its role for that save: `WaCa.Emit("SetSpecialisation", "<Name>")` (in a Clan Life scene:
  `Emit: SetSpecialisation = Herbalist`); it is kept with the save and beats the ini's `Role`.

**With WaCa Clan Life** the season and weather change the odds (leaf-bare x0.6, rain x0.8 for hunting, x1.2 for
fishing) and so does your cat's tiredness - received as cross-mod events, nothing to set up. Without it, the odds are
just the ones above.

Every roll is logged (`UE4SS.log`, `[WaCaHunting]`; `WaCaCore\WaCaNative.log`, `[hunt] landed on ...`).

## Install
**Updating to a new version:** the zip brings its own `config` files and replaces yours. Before you
extract it, copy `Wrc\Binaries\Win64\ue4ss\Mods\WaCaHunting\config` somewhere safe, and afterwards copy back the lines you had
changed. Your saves, and each save's mod data next to them, are never touched.

Needs **UE4SS for Warrior Cats** ([Nexus](https://www.nexusmods.com/warriorcatsclansoftheforest/mods/2)) and
**[WaCa Core](https://github.com/IkaronClaude/WaCa-Core)**. Extract the zip into the game's folder so that
`Wrc\Binaries\Win64\ue4ss\Mods\WaCaHunting` exists - it turns itself on. Uninstall: delete that folder.

Coming from the all-in-one WaCa ModKit 0.7? Its `hunting.ini`, `roles.ini` and `wading.ini` are this mod's - copy
yours over.

## For modders
Events this mod sends and takes are in WaCa Core's [EVENTS.md](https://github.com/IkaronClaude/WaCa-Core/blob/main/docs/EVENTS.md):
it takes `WorldFactors` (hunt, fish) and `TiredFactors` (hunt, damage) from any mod - so a mod of yours can make
hunting easier or harder too - and sends `RoleFactors` and the cat's wading `SpeedFactor`.

## Contributing
Ideas for hunting, bug reports and pull requests are very welcome - see [CONTRIBUTING.md](CONTRIBUTING.md).

## AI disclosure
Much of this code and documentation was written with AI assistance (Claude, by Anthropic), directed, play-tested and
released by the author.

## License
Apache License 2.0 (see LICENSE).
