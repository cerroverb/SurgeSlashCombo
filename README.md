# Surge Slash Combo

A REFramework mod for Monster Hunter Wilds that brings the great sword's Surge Slash Combo and Rage Slash from Monster Hunter Rise to Wilds.

**Version 0.2.6, prototype.** The moves, routes, timings and motion values follow Rise's own files and in-game recordings.

## Moves

- Y = Falling Slash I, II, III
- B = Vortex Slash I, II, III
- Y + B = Rising Slash I, II, III
- Follow-ups advance through stages I to III whichever of the three attacks starts the next stage.
- After a stage III move, the Strong Charge charges faster, as in Rise.
- Strong Wide Slash, then B = Vortex Slash II. Strong Charged Slash, then Y + B = Rising Slash II.
- Rage Slash replaces True Charged Slash. At full charge it plays the game's own full-charge sound and flash, at the same moment as the True Charged Slash.
- Vortex Slash III and the Rage charge have hyper armor, as in Rise. The Rage Slash itself has none, as in Rise.
- The action guide shows Rise's own move names in the game's text language.
- LT + Y + B with the sword sheathed swaps between the Rise moveset and the unchanged Wilds moveset.

## Package

The release has one zip with two options. Enable only one of them.

- **WITHOUT Ascendance Backport**: for Surge alone.
- **WITH Ascendance Backport**: for use with the [Ascendance Backport mod by LumineBot](https://github.com/LumineBot/Ascendance). Install the Ascendance Backport first and this option second, and let it replace the Ascendance Backport's great sword action guide and hit data files. It holds the Ascendance Backport's own files with the Surge entries added.

Each option contains the script, the animation bank, the great sword action guide files and the great sword hit data file. The Surge hits do no damage without the hit data file. An Ascendance Backport update replaces that file, so reinstall the WITH option after updating it.

## Install

Needs [REFramework](https://github.com/praydog/REFramework).

1. Close Wilds.
2. Install the zip with Fluffy Mod Manager and enable one option, or extract the contents of one option folder (without its modinfo.ini) into the game folder.
3. Start Wilds.

Settings are saved to `reframework/data/gs_surge_combo.json`.

## Options

The REFramework menu is titled "Surge Slash Combo and Rage Slash". Surge Slash Combo and Rage Slash can be switched on and off separately. Testing options, online sharing and the log file are under "Testing".

Online sharing is off by default. With it on in both games, both players see each other's moves. It has not been tested with a second player.

## Not yet ported

- Rise's stage III shout and two Rise effects on Vortex and Rising Slash.
- Rise's own Rage Slash effects at each charge level and on the release.
- Focus Mode is not supported.

## Compatibility

- Built for Wilds build 26623353 with REFramework HDR 01473.
- Do not combine it with another mod that replaces the great sword action guide or hit data files, other than through the WITH Ascendance Backport option.

## What is in this repo

`reframework/autorun/gs_surge_combo.lua` is the complete runtime script of the mod. The animation bank, action guide and hit data files are in the release zips only, because they contain files that belong to Capcom.

## Credits

praydog for REFramework. Long Sword Boost showed how to load a separate motion bank, Charge Blade Boost showed how to start an action from script, and NoFocusMode showed how to read the pad alongside the game. LumineBot and the Ascendance project for the Ascendance Backport, whose files the WITH option builds on.

## License

MIT, see LICENSE. It covers the code in this repo, not Capcom's files.
