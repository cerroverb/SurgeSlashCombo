# Surge Slash Combo

A REFramework mod for Monster Hunter Wilds that brings the great sword's Surge Slash Combo and Rage Slash from Monster Hunter Rise to Wilds.

**Version 0.2.10, prototype.** The moves, routes, timings and motion values follow Rise's own files and in-game recordings.

## Moves

- Y = Falling Slash I, II, III
- B = Vortex Slash I, II, III
- Y + B = Rising Slash I, II, III
- Follow-ups advance through stages I to III whichever of the three attacks starts the next stage.
- After a stage III move, the Strong Charge charges faster, as in Rise.
- Strong Wide Slash, then B = Vortex Slash II. Strong Charged Slash, then Y + B = Rising Slash II.
- Rage Slash replaces True Charged Slash. Its charge levels come at Rise's times. At full charge it plays the game's own full-charge sound and flash.
- Vortex Slash III and the Rage charge have hyper armor, as in Rise. The Rage Slash itself has none, as in Rise.
- The action guide shows Rise's own move names in the game's text language.
- LT + Y + B with the sword sheathed swaps between the Rise moveset and the unchanged Wilds moveset.

## Package

The release is one zip. It works alone and together with the [Ascendance Backport mod by LumineBot](https://github.com/cerroverb/Ascendance-Backport), in any install order.

It contains the script, the animation bank and Surge's action guide entries. The guide entries sit in the mod's own folder and are added to the game's guide when it starts, so no game file is replaced. The hits use the game's own hit data with Rise's motion values, so any great sword hit file works.

## Install

Needs [REFramework](https://github.com/praydog/REFramework).

1. Close Wilds.
2. Install the zip with Fluffy Mod Manager, or extract its contents (without modinfo.ini) into the game folder.
3. Start Wilds.

Settings are saved to `reframework/data/gs_surge_combo.json`.

## Options

The REFramework menu is titled "Surge Slash Combo and Rage Slash". Surge Slash Combo and Rage Slash can be switched on and off separately. Testing options, online sharing and the log file are under "Testing".

Online sharing is off by default. With it on in both games, both players see each other's moves. It has not been tested with a second player.

## Not yet ported

- Rise's stage III shout.
- Focus Mode is not supported. May or may not work. I don't use Focus Mode and have no interest in supporting it beyond fixing obvious bugs people report to me. Consider using my No Focus Mode mod btw https://www.nexusmods.com/monsterhunterwilds/mods/5346

Rise's hunter effects are left out on purpose. The moves keep Wilds' own effects.

## Compatibility

- Built for Wilds build 26623353 with REFramework HDR 01473.
- Tested alone and together with the Ascendance Backport.

## What is in this repo

`reframework/autorun/gs_surge_combo.lua` is the complete runtime script of the mod. The animation bank and action guide files are in the release zips only, because they contain files that belong to Capcom.

## Credits

praydog for REFramework. Long Sword Boost showed how to load a separate motion bank, Charge Blade Boost showed how to start an action from script, and NoFocusMode showed how to read the pad alongside the game. LumineBot and the Ascendance project for the Ascendance Backport.

## License

MIT, see LICENSE. It covers the code in this repo, not Capcom's files.
