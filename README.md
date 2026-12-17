# Surge Slash Combo

A REFramework mod for Monster Hunter Wilds that brings the Surge Slash Combo and Rage Slash great sword moves from Monster Hunter Rise: Sunbreak to Wilds.

**Version 0.1, prototype.** The moves and animations are in, but Rise's mechanics are not yet:

- Every Surge Slash uses the game's own Wide Slash and Rising Slash hit data, so they share one motion value. Rise gives Falling, Vortex and Rising Slash their own damage, element and part break values.
- Hyper armor on Vortex Slash III and Rage Slash, turning on Vortex Slash II and III, and the faster Strong Charge after a Vortex Slash III are missing.
- Some of Rise's routes are missing, for example Vortex Slash II after the Leaping Wide Slash and Rising Slash II after the Strong Charge.
- Rage Slash uses the True Charged Slash's hits and has no damage boost or armor of its own.

These are being worked on.

The Surge moves use their own animation bank and play through the game's great sword actions. They include their own animations, hit timing, cancels, sounds and ground-hit effects. Rage Slash replaces True Charged Slash when enabled.

## Moves

- Y = Falling Slash I, II, III
- B = Vortex Slash I, II, III
- Y + B = Rising Slash I, II, III
- Follow-ups advance through stages I to III whichever of the three attacks starts the next stage.
- LT + Y + B swaps between the Rise moveset and the unchanged Wilds moveset. The same switches are in the REFramework menu under "Surge Slash Combo and Rage Slash".
- Surge Slash Combo and Rage Slash can be switched on and off separately in the menu.
- With Great Sword Boost installed, the two mods share their animation and input state. Boost's extra actions continue to work while Surge is active.

## Install

Needs [REFramework](https://github.com/praydog/REFramework).

1. Close Wilds.
2. Install the release zip with Fluffy Mod Manager, or extract it into the game folder.
3. Start Wilds.

If Great Sword Boost is also installed, install Surge first and Boost second. Boost supplies the three action guide files that hold the entries for both mods, so keep Boost's copies when Fluffy asks.

With both installed, install Surge first and Boost second. Both scripts are needed. Surge plays on its own animation bank and does not replace the vanilla great sword animation file.

The release zip contains `reframework/autorun/gs_surge_combo.lua`, the animation bank and the action guide files. Settings are saved to `reframework/data/gs_surge_combo.json`.

## Options

The REFramework menu is titled "Surge Slash Combo and Rage Slash". It includes switches for the mod, the moveset swap, Surge Slash Combo, Rage Slash and the optional hold on a Rising Slash for the Wilds offset charge. Testing options, online sharing and the log file are under "Testing".

Online sharing is off by default. With it on in both games, both players see each other's moves. It has not been tested with a second player.

## Compatibility

- Built for Wilds build 26623353 with REFramework HDR 01473.
- Works alongside my Great Sword Boost mod. Install Surge first and Boost second.
- The action guides replace the great sword's three Wp00 guide files. Do not combine them with another mod that replaces those files. With both mods, use the versions supplied by Great Sword Boost.
- The game's own hit data is used for the Surge moves. No separate hit data replacement is needed.

## What is in this repo

`reframework/autorun/gs_surge_combo.lua` is the complete runtime script of the mod. The animation bank and action guide files that the script needs are in the release zip only, because they contain files that belong to Capcom.

The binary files are built from the original animations and the game's own great sword data. Building them requires extracted game files and is not a one-click process. See the private development notes that ship with the builds for the converter recipes.

## Credits

praydog for REFramework. Long Sword Boost showed how to load a separate motion bank, Charge Blade Boost showed how to start an action from script, and NoFocusMode showed how to read the pad alongside the game. Their work made this mod possible.

## License

MIT, see LICENSE. It covers the code in this repo, not Capcom's files.
