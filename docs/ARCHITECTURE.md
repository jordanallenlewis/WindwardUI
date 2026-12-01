# Architecture

WindwardUI arranges the interface of World of Warcraft Forever for any screen, device and set of addons. It is made for someone on their first character: one press at the first login, nothing afterwards.

## Promises

1. Nothing lies on top of anything else.
2. Any screen: 4:3 to 32:9, a phone in the hand to a TV across the room. Legible, and within comfortable view.
3. Keyboard or controller, switched while playing.
4. Changes of screen, device, addons, group and level are followed without being asked.
5. What is not needed now is out of sight, and back before it is needed.
6. Nothing protected is touched in combat, other addons' settings are written only on the player's word, everything can be taken back, and an error in one part leaves the rest running.

## The whole

```mermaid
flowchart LR
  E[Game events and state] --> S[Sense: facts]
  S --> P[Policy: calm, resting]
  P -- votes --> ST[Stage: only writer of visibility]
  C[Catalog: every element once] --> M[Measure: what is really seen]
  M -- sizes, obstacles --> V[Solve: pure]
  V -- places --> PI[Pin: only writer of position]
  ST --> G[What is on the screen]
  PI --> G
  G --> A[Guard: overlaps?]
  A -- arrange again, once --> V
  A -- still no room: yield --> ST
```

## Layers

Every file belongs to one layer and knows only the layers above it in this table. What has to go the other way goes over the bus. `tests/run.py` (`layers`, `bus`) fails when a file reaches past its layer, when policy touches the game, or when something is asked for that nobody answers.

| Layer | Files | Job |
| --- | --- | --- |
| Kernel | `Core`, `Bus`, `Store` | Options, guarded calls, events (`hear`, `emit`) and questions (`answer`, `ask`), saved settings with checks and copies |
| Knowledge | `Catalog`, `Devices`, `Theme` | Every element once; every kind of screen and how far away it is looked at from; colors, glass, and the game's own look |
| Policy | `Rules`, `Comfort`, `Solve` | Pure functions: what is needed, whether a fire works, how large, where. No game calls |
| Effect | `Stage`, `Sense`, `Screens`, `Share`, `Fonts`, `Place`, `Room` | The only ones that touch the screen: visibility, facts, sizes, positions |
| Experience | `Controller`, `Map`, `Layout`, `Focus`, `Xp`, `Rested`, `Windows`, `Chat`, `Bezel`, `Route`, `Prompt`, `Rest`, `Camp`, `Guard` | What a player notices. Each can be off, and an error in one leaves the rest running |
| Shell | `Starter`, `Changes`, `Menu`, `Welcome`, `Commands` | Autopilot, the options window, the first question, `/windward` |

## Sizes

Letters are measured as the eye does, in minutes of arc: at least 16 for text that is read (ISO 9241-303; 20 to 22 preferred), 12.5 for labels. A screen's kind gives its size and distance: phone 32 cm, handheld and iPhone Duo 35, tablet 40, laptop 55, monitor 62 to 75, TV 270; `Devices.lua` says where these come from. The kind is known from the resolution, the operating mode and, where many screens share a resolution, from the player's word. `comfort` takes the largest size at which the solver still fits everything; where even that is too small, what can be missed steps aside and only what is read grows.

## At a campfire

`ns.campState` (pure) turns auras into near, warming, fireside and blessed. Auras flicker, are renewed each minute and reach a hundred yards: states are held for a moment, the gift is told once per visit, and a fire without a camp ends its minute with nothing. The light, the card and the chat only follow. The chat grows into what is free (`ns.chatGrown`) and goes back to exactly what it was, also at a logout in between.

## Two looks

The options window and the first question are glass. What appears in the world while playing (the button to press, the card at a fire, rested experience) is made of the game's own parts: tooltip edge, its typeface, its buttons. Both are tested for contrast over snow, sand, fire, grass and a cave.

## Rules

- Positions are never fixed coordinates. They come from the screen, the margin, the sizes of things and what is around them. What a player places by hand is kept as an offset from the nearest anchor and goes first.
- The seen part of a frame counts, not the frame.
- Values the client keeps secret (alpha, rectangles, unit health) are stored and given back, never compared. A fact that cannot be read counts as "needed".
- Frames on the edge with a position meant for another screen are brought in from where their anchor says they are, not from where the client clamped them.
- A frame another addon fights for is let go.

## Rest

Away while resting and nothing is going on for 4 seconds. Any of these brings all of it back at once: combat, a hostile target, a spell, a held trigger or modifier, a spell on the cursor, Edit Mode. Single groups stay while they are needed:

| Group | Stays while |
| --- | --- |
| Buffs | one is about to run out |
| Debuffs | there is one |
| Player and pet | health changed in the last seconds |
| Target | there is one |
| Action buttons | below level 6, or someone to talk to without a prompt |

Minimap, quest list, group, chat, XP bar, menu and bag buttons never fade.

## Reviewed

Two independent reviews tried to break the draft. What they and the live tests changed:

| Found | Now |
| --- | --- |
| Health below 95% cannot be read: it is secret | Times of `UNIT_HEALTH` events |
| EllesmereUI reads alpha back and keeps it | Its bars are shown or hidden, never in between |
| Without the ability ring there is no telling what a button does to an NPC | It stays for someone to talk to, unless the prompt says so |
| Hiding what overlaps could hide what matters | Only elements marked as able to yield, never in combat |
| A size for legibility could leave no room | The largest size at which the solver still fits everything |
| The size for a small screen stayed on the next one | It is given back with the screen |
| The quest list kept a position from an ultrawide and stood flush on the edge | The edge rule above |
| Undo on a second character would switch off the wrong addons | Undo knows who was set up |
| The first question was lost with a disconnect | It waits for an answer |
| Old layouts would jump | Existing layouts stay until "Arrange now" |

## Tests

`python tests/run.py` runs the Lua outside the game: the stage with secret and changing values, the calm truth table and its timing, settings of every released version, the five most common resolutions and five more with controller and keyboard at three margins, 32:9, phones, tablets and the iPhone Duo, obstacles, elements placed by hand, random screens, the campfire minute by minute, the contrast of all text, and the layers.
