# Architecture (4.0: the steward)

WindwardUI looks after the addons a player already has. It finds them, sets them up to work together, and places their frames for the screen the game is on. It draws nothing of its own while playing: every bar, frame, font, map and bag is another addon's, set up through that addon's own settings.

It is made for someone who wants a good interface and does not want to set up ten addons by hand: one press, nothing afterwards, on any screen.

## Why 4.0

Up to 3.1, WindwardUI did a lot itself: XP bar, rested experience, fonts, chat, minimap bezel, windows, quest focus, and it held other addons' frames in place while playing. EllesmereUI does most of that better, and from 10.0 it even fits its own layout to the screen in its setup wizard. What no addon does is the part in between:

- EllesmereUI fits its layout once, at the wizard's Finish. On another screen (Moonlight to an iPad, the TV, a handheld) it keeps the first screen's layout.
- No addon knows about the others. EllesmereUI's layout ignores OpenMap Minimap, Questie, Spoken, Dialogue UI and Shortest Path Forever, and the other way round.
- Each addon has its own settings to learn.

That is the whole job of 4.0.

## Promises

1. Nothing lies on top of anything else, on any screen from 4:3 to 32:9, a phone in the hand to a TV across the room.
2. WindwardUI never draws, skins or replaces what another addon does. If an addon does it, WindwardUI sets that addon up.
3. Positions are written into each addon's own saved positions, the way its own mover would. Frames are not held in place while playing.
4. Every screen keeps its own layout. A new screen gets one at once; a known one gets its own back.
5. Other addons' settings are written only on the player's word, value by value, and every value can be taken back.
6. Nothing is written in combat, and an error in one addon's part leaves the rest running.

## The whole

```mermaid
flowchart LR
  D[Detect: which addons, which versions] --> AD[Adapters: one per addon]
  AD -- frames, sizes, obstacles --> M[Measure]
  SC[Screens: size, kind, distance] --> V
  M --> V[Solve: pure]
  V -- rects --> W[Write: each adapter saves its own positions]
  AD -- recipe --> R[Setup: settings that work together]
  W --> G[Guard: overlaps? report, arrange again once]
  W --> SV[Per-screen store]
```

## Adapters

One file per addon in `Adapters/`, all with the same shape. An adapter is the only place that knows an addon's frame names and saved-variable layout. Adding an addon means adding one file.

```lua
ns.adapter {
  id = "OpenMapMinimap",            -- folder name
  name = "OpenMap Minimap",
  page = "openmap-minimap",         -- CurseForge slug, for the list of what is missing
  tested = { "1.4" },               -- versions the tests ran against; others work with a warning in the log
  elements = {                      -- what it places on the screen, by catalog key
    mm = { frame = "OpenMapMinimapFrame", size = function() ... end,
           write = function(rect) ... end,  -- saves the position the addon's way
           live = true },                   -- the addon applies it without a reload
  },
  recipe = { { "OpenMapMinimapDB", { "shape" }, "square" }, ... }, -- Autopilot's values
  obstacles = function() ... end,   -- what it shows that is not placed (nil: nothing)
}
```

| Addon | Places | How positions are written |
| --- | --- | --- |
| EllesmereUI | bars, unit frames, resource and cooldown bars, auras, meters, raid and party, tooltip anchor, queue eye | each Unlock Mode element's own `savePos(key, point, relPoint, x, y)` |
| OpenMap Minimap | minimap | `OpenMapMinimapDB` position |
| Questie | quest tracker | `QuestieConfig` tracker location |
| Spoken | speech frame | `SpokenSettings` frame position |
| Dialogue UI | (window: room around it) | none, obstacle only |
| Shortest Path Forever | compass, arrow | `ShortestPathForeverDB` |
| Better Forever XP | XP bar | `BetterForeverXPDB` |
| Baganator, Leatrix Plus | (windows, settings) | recipe only |
| Blizzard (no addon) | Edit Mode frames | never written: obstacles only |

Frames no adapter knows are obstacles.

### EllesmereUI

EllesmereUI is the largest and changes most often, so its adapter keeps to what it publishes: the plugin API (`RegisterPlugin`, `OpenPlugin`) and each Unlock Mode element's own `savePos`/`loadPos`. Where it must read a field starting with `_` (the list of registered elements), it reads it in one function with a fallback, and `tests/run.py` checks that function against the EllesmereUI source of every tested version. While Unlock Mode is open, or the EllesmereUI wizard runs, WindwardUI writes nothing.

When EllesmereUI is installed, WindwardUI's options also appear as a section in EllesmereUI's options window. `/windward` keeps its own small window for players without EllesmereUI.

## Per screen

`Screens` keys each screen by its physical size. For each, the store keeps:

- the margin, interface size and kind (monitor, TV, handheld, phone, tablet), as in 3.x;
- what was written for it, per adapter and element.

On `DISPLAY_SIZE_CHANGED` (out of combat): a known screen gets its saved positions written back; a new one is measured, solved and written. Adapters marked `live` apply at once. For the others, WindwardUI asks for one reload, with a button, and never reloads by itself.

A frame the player moves by hand in its own addon is noticed the next time WindwardUI reads its saved position: it is kept on that screen and the rest is arranged around it.

## Setup (formerly Autopilot)

One press turns on the installed addons that belong together and writes each adapter's recipe, with the same rules as 3.x: other addons save their settings on reload, so values are written at `PLAYER_LOGOUT`, after them; what was there before is kept value by value and put back by undo; addons installed later are set up when they first load. Addons cannot install other addons, so the page lists what is missing with its CurseForge name.

## Sizes

Unchanged from 3.x: letters are measured in minutes of arc (16 for text that is read, 12.5 for labels), from the screen's kind, size and viewing distance (`Devices.lua`). The interface size becomes the scale handed to EllesmereUI (`ppUIScale`) or, without it, the game's UI scale.

## Layers

| Layer | Files | Job |
| --- | --- | --- |
| Kernel | `Core`, `Bus`, `Store` | options, guarded calls, events and questions, saved settings with checks and copies |
| Knowledge | `Catalog`, `Devices` | every element once (key, kind, whether it can yield); every kind of screen |
| Policy | `Comfort`, `Solve` | pure: how large, where. No game calls |
| Adapters | `Adapters/*` | the only files that know another addon |
| Effect | `Detect`, `Measure`, `Write`, `Screens`, `Share`, `Rest` | read what is there, write positions and settings, fade while resting |
| Shell | `Setup`, `Guard`, `Changes`, `Menu`, `Plugin`, `Welcome`, `Commands` | the one press, checks, the options window, the EllesmereUI section, `/windward` |

`tests/run.py` (`layers`) fails when a file outside `Adapters/` names another addon's frame or saved variable.

## What moved out

| 3.x part | Now |
| --- | --- |
| Fonts | EllesmereUI's fonts |
| Xp, Rested | Better Forever XP, or EllesmereUI's data bars |
| Chat | EllesmereUI Chat, or Chattynator |
| Bezel | OpenMap Minimap |
| Windows | EllesmereUI windows, BlizzMove |
| Focus | Questie's tracker |
| Place (pinning frames) | `Write`, through each addon's own positions |
| Campfires | **WindwardUI Campfires**, its own addon |
| Prompt (the button to press) | **WindwardUI Prompt**, its own addon |
| Route (Shortest Path on OpenMap's map) | **WindwardUI Route**, its own addon |

The three new addons live in this repository and are released with it. Setup turns them on like any other addon it knows.

`Rest` stays: EllesmereUI's visibility rules know combat, mouseover and group, not inns and cities. It sets the EllesmereUI visibility where one fits and fades the rest itself, with the 3.x rules below.

## Rest

Away while resting and nothing is going on for 4 seconds. Combat, a hostile target, a spell, a held trigger or modifier, a spell on the cursor or Edit Mode brings everything back at once.

| Group | Stays while |
| --- | --- |
| Buffs | one is about to run out |
| Debuffs | there is one |
| Player and pet | health changed in the last seconds |
| Target | there is one |
| Action buttons | below level 6, or someone to talk to |

## From 3.x

- Layouts stay as they are until the player presses "Arrange now". Nothing moves at the update.
- Extras that moved out are switched off with a line in chat naming the addon that does it now.
- 3.x Autopilot undo records are kept, so undo still works after the update.

## Rules

- Positions are never fixed coordinates: they come from the screen, the margin, the sizes of things and what is around them.
- The seen part of a frame counts, not the frame.
- Values the client keeps secret are stored and given back, never compared. A fact that cannot be read counts as "needed".
- An addon whose saved positions change under WindwardUI more than once on the same screen is let go on that screen and treated as an obstacle.

## Tests

`python tests/run.py` runs the Lua outside the game: the solver on the five most common resolutions and five more, 32:9, phones, tablets and the iPhone Duo, with controller and keyboard at three margins; each adapter against stub saved variables and, for EllesmereUI, against its real source; a screen change, back and forth, with positions written and given back; setup and undo; settings from every released version; the layers.
