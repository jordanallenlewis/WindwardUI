<p align="center"><img src="docs/hero.png" alt="WindwardUI: change screens, not settings"></p>

**Simple. Dynamic. Immersive.** WindwardUI is a World of Warcraft Forever addon that arranges, scales and spaces your interface for the screen you are on. Ultrawide monitor, 4K TV, laptop, tablet stream or handheld: the same interface, in place, every time.

![The same interface on four aspect ratios](docs/shapes.png)

## What it does

- **Arranges itself.** Positions come from the screen's size and aspect ratio, not from saved coordinates. Buffs, boss frames, raid frames, damage meters, minimap, tooltip, loot rolls and alerts each get a free place, with the same margin on every side.
- **Remembers every screen.** Each resolution keeps its own margin, interface size and layout, and gets it back when the game is on that screen again. Made for one PC that streams to many devices with Moonlight, Sunshine or Steam Link.
- **Works around your other addons.** It knows EllesmereUI, OpenMap Minimap, Spoken and Shortest Path Forever, and the default interface. Frames it does not know are treated as occupied space.
- **Makes room for windows.** What an open shop, bag or map would cover steps out of sight until it closes, and item tooltips go beside it.
- **Share a layout as a code.** One short line of text. Whoever pastes it gets your layout, fitted to their screen.
- **Leaves your settings alone.** Unless you turn on Autopilot, no other addon's settings are written. Positions and Edit Mode never are. Turn it off, reload, and everything is back where you had it.
- **Watches the result.** A frame that appears later and lands on something is arranged around. Where there is no room for both, what can be missed steps aside.
- **Easy on the eyes.** With Autopilot, the size of the interface and its text follows the size of the screen and how far away it is looked at from, measured in minutes of arc. Phones, iPhone Duo, handhelds, tablets, laptops, monitors and TVs; where there is less room, what can be missed steps aside.
- **Survives updates.** Your layout stays as it is when the addon is updated, and a copy of your settings is made before they change.

## Autopilot

New to the game, or not picky? The first login asks one question. One press turns on every extra and the addons below, and gives them settings that work well together, on any screen, with controller or keyboard. Addons you install later are set up too. One press takes it all back.

It uses EllesmereUI, Questie, Shortest Path Forever, OpenMap, OpenMap Minimap, Spoken, Dialogue UI, Better Forever XP, Leatrix Plus, and Baganator with a controller. None of them is included: each is its author's own work, installed and updated from its own page. Addons cannot install other addons, so the page lists what is missing.

## Extras

Out of the box it only arranges. Everything below is an extra, off until you turn it on:

- Rest: in inns and cities, buffs and what is for a fight fade away while nothing is going on
- Campfires: a warm light and embers while sitting works, a countdown, a chat that grows for as long as you sit, and the people around one press away
- The minimap as a plain picture: its frame and buttons only while the mouse is on it (with OpenMap Minimap)
- How much rested experience there is, in percent, at the XP bar
- Better Forever XP in the colors of the game's world: a bronze edge on a dark ground, deep blue while rested, violet otherwise
- The XP bar on the top edge: Better Forever XP's, or EllesmereUI's
- With a controller: only the focused quest on the right, and a map button that opens the full-screen map with a cursor
- The button to press (the interact key with a keyboard), over whoever or whatever it is for; with a controller also a list of what the buttons do while LB + RB are held
- With a controller: larger shop, bank, mail, trainer and bag windows, and Baganator's bags for as long as the controller interface is on
- With a controller: Shortest Path Forever's route on OpenMap's full-screen map
- With a controller: hold X to sheathe or draw the weapon
- Hide or show the chat: hold B, `/windward hide`, or a key of your choice
- Fonts: typeface, size, outline and color for each kind of game text
- Follow the device in use: switch between the keyboard and controller interface by picking one up (a notice says the interface reloads, and your next press does it)

## The options window

`/windward`, the game menu, the addon list, or a key of your choice. For mouse and controller.

| | |
| --- | --- |
| ![Home](docs/home.png) | ![Screens](docs/screens.png) |
| ![Layout](docs/layout.png) | ![Elements](docs/elements.png) |
| ![Fonts](docs/fonts.png) | ![Share](docs/share.png) |

## Install

From [CurseForge](https://www.curseforge.com/wow/addons/windwardui), or download the zip from [Releases](https://github.com/jordanallenlewis/WindwardUI/releases) and put the `WindwardUI` folder in `World of Warcraft\_forever_\Interface\AddOns`. No other addon is needed.

## Updates

An addon cannot download anything or change its own files, so a small program does that beside the game: the WindwardUI updater ([`windwardui_updater.py`](updater/windwardui_updater.py), also attached to every release). It needs Python 3 and nothing else, and runs on Windows, macOS, Linux and the Steam Deck.

```
python windwardui_updater.py --install
```

That starts it now and with the computer from then on. Every half hour it asks GitHub for the newest release and downloads it. In the game WindwardUI then says, at a quiet moment, that a new version is ready, with one button: **Update now**. The interface reloads, the updater puts the new version in place (the old one is kept in `~/.windwardui/backup`), and it reloads once more into it. With Autopilot on, what the new version adds is turned on too, and said in the chat.

- `/windward updates off`: no more of these cards
- `/windward autoupdate on`: install new versions without asking; the next reload or login uses them
- `/windward update`: the card again
- `python windwardui_updater.py --uninstall`: no longer start with the computer

Without the updater, WindwardUI still learns of a new version from other players' WindwardUI in your guild or group (through addon messages, never the chat), and says so once.

## Commands

| Command | What it does |
| --- | --- |
| `/windward` | Open the options |
| `/windward refresh` | Arrange again now |
| `/windward use <code>` | Use a layout someone shared |
| `/windward undo` | Back to your layout from before the code |
| `/windward margin 40` | Distance from the screen edges, for TVs that cut them off |
| `/windward update` | Install a new version that is ready |
| `/windward restore` | Settings from before the last update |
| `/windward autopilot` | The Autopilot page |
| `/windward hide` | Hide or show the chat |
| `/windward welcome` | The first question again |
| `/windward fire` | What a campfire looks like |
| `/windward rest on` | Fade combat elements in inns and cities |
| `/windward help` | All commands |

## Streaming to other devices

In Moonlight, choose the native resolution of each device and let the host change the display to it (Sunshine, Apollo and Vibepollo can). The game takes that resolution and WindwardUI takes up the layout it keeps for it. A device seen for the first time is arranged at once and added to the Screens page.

An iPhone, iPhone Duo or iPad is recognized by its own resolution, and its camera and round corners are kept clear. A resolution that many screens share (1920x1080, 3840x2160) is taken for a monitor: if it is a TV or a phone, change it once on the Screens page.

## Good to know

- Nothing moves in combat. What a fight held back is done when it ends.
- EllesmereUI's chat and Edit Mode's own unit frames and action bars stay where you put them. The rest is arranged around them.
- On narrow screens (4:3) with a crowded interface there may not be room for everything. What comes and goes, like the speech panel, then covers as little as possible.
- Tested in the game at 1920x1080, 2560x1440, 2560x1600, 3440x1440 and 3840x2160 with controller and keyboard, at 1366x768 with a keyboard, and once with nothing but the default interface. Other shapes are checked by the tests. Raids and other full interface addons have had little testing in the game. Reports are welcome: `/windward`, Bug report.

## How it works

[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

## Support

WindwardUI is free. If it saves you an evening of dragging frames, you can [buy me a coffee](https://ko-fi.com/jordanallenlewis).

## License

MIT. The fonts are Geist Serif and Schibsted Grotesk under the SIL Open Font License; the license texts are in `WindwardUI/Media`.
