# Working on WindwardUI

People's layouts must survive every update. These rules keep it that way, and `tests/run.py` checks them.

## Rules

1. **Settings.** A saved key is never renamed or given another meaning. A change of shape is a step in `MIGRATE` (`Store.lua`) and raises `SCHEMA`. A copy of the settings is made before the steps run. Unknown keys are left alone.
2. **Layouts.** `tests/layouts.json` holds the layout for every screen shape. A change to it needs a higher `ENGINE` (`Place.lua`) and `python tests/run.py --accept`. Players keep the layout their older engine made until they press Arrange now.
3. **Codes.** A letter in a layout code (`Share.lua`) is never given another meaning. Codes in the tests work for ever.
4. **Off by default.** Arranging is the addon. Everything else is an extra, and off until the player turns it on.
5. **Nothing written elsewhere.** Not other addons' saved settings, not Edit Mode. No frame moves in combat.
6. **Parts fail alone.** Event handlers and tickers run behind `ns.guard`. A part that keeps failing stops by itself.
7. **Each release adds a line** to `OLD` in `tests/run.py` with the settings that version saves.

## Releasing

Raise `## Version` in the toc, add the version to `Changes.lua`, push to main. The workflow checks it, makes the zip, the GitHub release and the CurseForge file. A version that fails the checks is not released.

New game versions are handled by `game.yml`: once a day it compares the game's version with the toc, and if it is newer, marks the addon, checks it and releases it.

## Checking

```
pip install lupa
python tests/run.py
```
