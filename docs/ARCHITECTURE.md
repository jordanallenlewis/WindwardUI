# Architecture

WindwardUI 2 arranges the interface of World of Warcraft Forever for any screen, device and set of addons. It is made for someone on their first character: one press at the first login, nothing afterwards.

## Promises

1. Nothing lies on top of anything else.
2. Any screen: 4:3 to 32:9, 720 lines to 4K. Legible, and within comfortable view.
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

| Part | File | Job |
| --- | --- | --- |
| Catalog | `Catalog.lua` | Every frame WindwardUI knows, once: how to find it, what it is for, whether it fades, who yields |
| Sense | `Sense.lua` | Facts (resting, combat, target, held trigger, health lost) and two pure functions that decide what is needed |
| Stage | `Stage.lua` | One place sets alpha. Each reason has a vote; the lowest is shown; without votes the frame's own value returns |
| Measure, Solve, Pin | `Place.lua` | Sizes in, rectangles out. `ns.solve` is pure; only `pin` moves the elements |
| Guard | `Guard.lua` | Looks at the result, arranges once around what appeared, then lets the less important make way |
| Rest | `Rest.lua` | Inns and cities: combat elements away, the mouse brings back what it is on |
| Screens | `Screens.lua` | One record per resolution: margin, size, layout. Interface size that can be read, as far as all fits |
| XP bar | `Xp.lua` | Better Forever XP if installed, else EllesmereUI's or the game's: position and width from the screen |
| Autopilot, welcome | `Starter.lua`, `Welcome.lua` | The one press, and its undo |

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

`python tests/run.py` runs the Lua outside the game: the stage with secret and changing values, the calm truth table and its timing, settings of every released version, the five most common resolutions and five more with controller and keyboard at three margins, 32:9, obstacles, elements placed by hand, random screens.
