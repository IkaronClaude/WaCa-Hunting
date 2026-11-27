# Nexus Mods page - WaCa Hunting

<!-- Paste-ready text for the Nexus Mods upload form. Replace the TODO links once the pages exist. -->

**Name:** WaCa Hunting (experimental)
**Version:** 0.8.1
**Category:** Gameplay
**Summary (short description, max 350 characters):**
Hunting with skill and chance: catches that depend on your rank and the prey, prey that hears you on loud ground,
scent trails in sense mode, StarClan's guidance, fishing with startled fish, water that slows you, and a
specialisation for your cat. Every part opt-in.

---

## Description
In the game every pounce is a sure catch. **WaCa Hunting** makes hunting a skill - hunting by chance, fleeing prey and fishing
are **on by default**; the wind, scent trails and StarClan's guidance are experimental and off. Every switch is in `config\hunting.ini`.

- **Hunting by chance** - your rank's chance (apprentice 20%, warrior 80%, deputy and leader more) x the prey's
  (rabbits are hard), always a small chance to miss. The chance shows over the prey. Fights against cats stay the
  game's.
- **Mind your step** - land from noisy leaf litter and the prey hears you and gets away.
- **Prey that flees** when it notices you.
- **Scent trails** - in sense mode a trail of scent puffs leads to the prey nearby.
- **StarClan's guidance** - in sense mode a trail leads to prey you can't see yet.
- **Fishing** - fish scatter when you walk up; keep still and they come back to bite (RiverClan cats are better at it).
- **Wading** - there's no swimming in the game; water now slows your cat, RiverClan cats less.
- **A specialisation** - Hunter, Tracker or Fighter: better at some things, worse at others. Make your own.

**With WaCa Clan Life** the season, weather and your cat's tiredness change the odds too - leaf-bare is lean, rain
spoils the hunt but helps fishing.

## Requirements
- **UE4SS for Warrior Cats** - https://www.nexusmods.com/warriorcatsclansoftheforest/mods/2
- **WaCa Core** - TODO: Nexus link
- Optional: **WaCa Clan Life** - TODO: Nexus link

## Installation
**Updating to a new version:** the zip brings its own `config` files and replaces yours. Before you
extract it, copy `Wrc\Binaries\Win64\ue4ss\Mods\WaCaHunting\config` somewhere safe, and afterwards copy back the lines you had
changed. Your saves, and each save's mod data next to them, are never touched.

1. Install UE4SS for Warrior Cats and WaCa Core (see their pages).
2. Extract this zip into the game's folder (Steam > right-click the game > Manage > Browse local files):
   `Wrc\Binaries\Win64\ue4ss\Mods\WaCaHunting` exists afterwards.
3. Turn on what you'd like: `config\hunting.ini` in that folder (`[Chance] On = 1` and so on).

**Updating from the old all-in-one "WaCa ModKit" (0.7 or older):** remove it first (see WaCa Core's page); its
`hunting.ini`, `roles.ini` and `wading.ini` are this mod's - copy yours over.

**Uninstall:** delete `ue4ss\Mods\WaCaHunting`. Vortex: untested - install manually.

## Compatibility
- Tested with the Steam version of the game, October 2026 build.
- The open world's charging prey are different creatures from pounce prey - "prey flees" doesn't cover them yet.

## Source code & contributing
Open source (Apache 2.0): https://github.com/IkaronClaude/WaCa-Hunting - ideas, balance feedback and pull
requests are very welcome (GitHub issues or the comments here).

## AI disclosure
Much of this mod's code and documentation was written with AI assistance (Claude, by Anthropic), directed,
play-tested and released by the author. It reuses the game's own effects - no AI-generated art or audio.

## Permissions
Open source under the Apache License 2.0: use it, modify it, include it in modpacks, upload changed versions - keep
the licence and credit, and say what you changed.

## Changelog
- 0.9.0 - hunting by chance, fleeing prey and fishing ON by default (the mod's main features - they were all
  off, so the mod did little out of the box). The wind (no on-screen indicator yet), scent trails and StarClan's
  guidance stay off.
- 0.8.1 - the wind is announced only once you are in the world (it was said over the main menu); for mod makers:
  PreyScented reaches other mods (the prey's path, not the actor).
- 0.8.0 - first release as its own mod (from the all-in-one WaCa ModKit 0.7).
