# Surge Slash Combo

A REFramework mod for Monster Hunter Wilds that brings the Surge Slash Combo and Rage Slash great sword moves from Monster Hunter Rise: Sunbreak to Wilds.

**Version 0.2.3, prototype.** The moves, routes, timings and motion values follow Rise's own files and in-game recordings.

## Moves

- Y = Falling Slash I, II, III
- B = Vortex Slash I, II, III
- Y + B = Rising Slash I, II, III
- Follow-ups advance through stages I to III whichever of the three attacks starts the next stage.
- After a stage III move, the Strong Charge charges faster, as in Rise.
- Strong Wide Slash, then B = Vortex Slash II. Strong Charged Slash, then Y + B = Rising Slash II.
- Rage Slash replaces True Charged Slash.
- Vortex Slash III and the Rage charge have hyper armor, as in Rise. The Rage Slash itself has none, as in Rise.
- LT + Y + B with the sword sheathed swaps between the Rise moveset and the unchanged Wilds moveset.

## Packages

There are two zips on the release page. Install only one of them.

- **Surge Slash Combo 0.2.3**: for Surge alone.
- **Surge Slash Combo 0.2.3 for Ascendance**: for use with Ascendance. Install Ascendance first and this package second, and let it replace Ascendance's great sword action guide and hit data files. It holds Ascendance's own files with the Surge entries added.

Each zip contains the script, the animation bank, the great sword action guide files and the great sword hit data file. The Surge hits do no damage without the hit data file. An Ascendance update replaces that file, so reinstall the Ascendance package after updating Ascendance.

## Install

Needs [REFramework](https://github.com/praydog/REFramework).

1. Close Wilds.
2. Install the zip with Fluffy Mod Manager, or extract it into the game folder.
3. Start Wilds.

Settings are saved to `reframework/data/gs_surge_combo.json`.

## Options

The REFramework menu is titled "Surge Slash Combo and Rage Slash". Surge Slash Combo and Rage Slash can be switched on and off separately. Testing options, online sharing and the log file are under "Testing".

Online sharing is off by default. With it on in both games, both players see each other's moves. It has not been tested with a second player.

## Not yet ported

- Rise's stage III shout and two Rise effects on Vortex and Rising Slash.
- Focus Mode is not supported.

## Compatibility

- Built for Wilds build 26623353 with REFramework HDR 01473.
- Do not combine it with another mod that replaces the great sword action guide or hit data files, other than through the Ascendance package.

## What is in this repo

`reframework/autorun/gs_surge_combo.lua` is the complete runtime script of the mod. The animation bank, action guide and hit data files are in the release zips only, because they contain files that belong to Capcom.

## Credits

praydog for REFramework. Long Sword Boost showed how to load a separate motion bank, Charge Blade Boost showed how to start an action from script, and NoFocusMode showed how to read the pad alongside the game. The Ascendance project for Ascendance, whose files the Ascendance package builds on.

## License

MIT, see LICENSE. It covers the code in this repo, not Capcom's files.
