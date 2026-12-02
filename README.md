<p align="center"><img src="docs/hero.png" alt="WindwardUI: change screens, not settings"></p>

**Your addons, together.** WindwardUI is a World of Warcraft Forever addon that looks after the addons you already have. It finds them, sets them up to work as one, and places their frames for the screen you are on: ultrawide monitor, 4K TV, laptop, tablet stream or handheld.

It draws nothing of its own while you play. Every bar, frame, map and bag is another addon's, set up through that addon's own settings.

![The same interface on four aspect ratios](docs/shapes.png)

## What it does

- **Places every addon's frames for this screen.** Positions come from the screen's size and aspect ratio and from what is on it. EllesmereUI's bars and unit frames, OpenMap Minimap, Spoken and Shortest Path Forever are placed the way their own movers would: their saved position is written and the addon puts the frame there.
- **Remembers every screen.** Each resolution keeps its own margin, interface size and layout. Made for one PC that streams to many devices with Moonlight, Sunshine or Steam Link.
- **Sets your addons up to work together** (Autopilot). One press, and it can be taken back value by value.
- **Never fights another addon.** Nothing is held in place while you play. Frames linked to each other in EllesmereUI's Unlock Mode keep following each other, and nothing is written while Unlock Mode is open.
- **Gives everything back.** Turn arranging off and every frame goes back where its addon had it.
- **Easy on the eyes.** With Autopilot, the size of the interface follows the size of the screen and how far away it is looked at from.
- **Share a layout as a code.** Whoever pastes it gets your layout, fitted to their screen.

## Autopilot

The first login asks one question. One press turns on the addons below that are installed and gives them settings that work well together, on any screen, with controller or keyboard. Addons you install later are set up too. One press takes it all back.

EllesmereUI, Questie, Shortest Path Forever, OpenMap, OpenMap Minimap, Spoken, Dialogue UI, Better Forever XP, Leatrix Plus, Lucid, Embers, Forever Interact, and Baganator with a controller. None of them is included: each is its author's own work, installed and updated from its own page. Addons cannot install other addons, so the page lists what is missing.

WindwardUI does not do what one of these does already. Before something new is added to WindwardUI, the question is whether an addon does it, or nearly does it; then that addon is set up, or helped.

## With EllesmereUI

WindwardUI has its own section in EllesmereUI's options: arrange for this screen, sizes for your eyes, arrange now, and Autopilot.

## The options window

`/windward`, the game menu, the addon list, or a key of your choice. For mouse and controller.

| | |
| --- | --- |
| ![Home](docs/home.png) | ![Screens](docs/screens.png) |
| ![Layout](docs/layout.png) | ![Elements](docs/elements.png) |

## Install

From [CurseForge](https://www.curseforge.com/wow/addons/windwardui), or download the zip from [Releases](https://github.com/jordanallenlewis/WindwardUI/releases) and put the `WindwardUI` folder in `World of Warcraft\_forever_\Interface\AddOns`. No other addon is needed.

## Commands

| Command | What it does |
| --- | --- |
| `/windward` | Open the options |
| `/windward refresh` | Arrange again now |
| `/windward use <code>` | Use a layout someone shared |
| `/windward undo` | Back to your layout from before the code |
| `/windward margin 40` | Distance from the screen edges, for TVs that cut them off |
| `/windward restore` | Settings from before the last update |
| `/windward autopilot` | The Autopilot page |
| `/windward welcome` | The first question again |
| `/windward help` | All commands |

## Streaming to other devices

In Moonlight, choose the native resolution of each device and let the host change the display to it (Sunshine, Apollo and Vibepollo can). The game takes that resolution and WindwardUI takes up the layout it keeps for it. A device seen for the first time is arranged at once and added to the Screens page.

An iPhone, iPhone Duo or iPad is recognized by its own resolution, and its camera and round corners are kept clear. A resolution that many screens share (1920x1080, 3840x2160) is taken for a monitor: if it is a TV or a phone, change it once on the Screens page.

## Good to know

- Nothing moves in combat. What a fight held back is done when it ends.
- Edit Mode's own unit frames and action bars stay where you put them. The rest is arranged around them.
- On narrow screens (4:3) with a crowded interface there may not be room for everything. What comes and goes, like the speech panel, then covers as little as possible.
- Tested in the game at 1920x1080, 2560x1440, 2560x1600, 3440x1440 and 3840x2160 with controller and keyboard, at 1366x768 with a keyboard, and once with nothing but the default interface. Other shapes are checked by the tests. Raids and other full interface addons have had little testing in the game. Reports are welcome: `/windward`, Bug report.

## How it works

[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

## Support

WindwardUI is free. If it saves you an evening of dragging frames, you can [buy me a coffee](https://ko-fi.com/jordanallenlewis).

## License

MIT. The fonts are Geist Serif and Schibsted Grotesk under the SIL Open Font License; the license texts are in `WindwardUI/Media`.
