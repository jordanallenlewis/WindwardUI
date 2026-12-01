# WindwardUI

A World of Warcraft Forever addon for people who play on more than one screen: a desk monitor, a TV, a tablet stream, a handheld. It arranges the interface for whatever screen the game is on, around the other addons you run, and does it again when the screen changes.

## What it does

- **Arranges itself.** Positions come from the current screen size and aspect ratio, not from fixed coordinates. Buffs, debuffs, boss frames, group frames, damage meters, tooltip, loot rolls, alerts and error text each get a free spot.
- **Works around other addons.** Frames it does not know are treated as occupied space. It never moves them. Frames from EllesmereUI and OpenMap Minimap that run off the screen are pulled back on.
- **Leaves your settings alone.** It does not write to other addons' saved positions or to Edit Mode. Turn it off and everything is back where you had it after a `/reload`.
- **Keyboard and controller.** The layout runs in both. With the game's controller interface it also sets the ability ring on the bottom edge, shows only the focused quest on the right, and makes the map button open the full-screen map with a cursor.

## Install

Download the zip from [Releases](https://github.com/jordanallenlewis/WindwardUI/releases) and put the `WindwardUI` folder in `World of Warcraft\_forever_\Interface\AddOns`.

No other addon is required. It knows the frames of EllesmereUI, OpenMap Minimap, Spoken and Shortest Path Forever, and the default interface for the rest.

## Commands

| Command | What it does |
| --- | --- |
| `/windward` | List the options |
| `/windward layout` | Arranging on or off |
| `/windward xptop` | EllesmereUI XP bar on the top edge |
| `/windward focus` | With a controller, only the focused quest |
| `/windward map` | With a controller, the map button opens the full-screen map |
| `/windward autopad` | Follow the device in use (off by default; switching reloads the interface, never in combat) |
| `/windward margin 40` | Distance from the screen edges, for TVs that cut them off |
| `/windward refresh` | Arrange again now |

Options apply after `/reload`.

## Good to know

- Nothing moves in combat. What a fight held back is done when it ends.
- EllesmereUI's chat and Edit Mode's own unit frames and action bars stay where you put them. The rest is arranged around them.
- On narrow screens (4:3) with a crowded interface there may not be room for everything. Elements then keep their preferred spot.
- Tested so far on one 4:3 screen at 2732x2048, with keyboard and controller. Other aspect ratios are checked with the layout arithmetic, not in the game. The layout without EllesmereUI, in raids and beside other full interface addons has had little testing. Reports are welcome.

## License

MIT
