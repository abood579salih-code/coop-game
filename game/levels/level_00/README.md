# Level 00 "Orientation Day": tutorial

The tutorial course from [`docs/levels/level_00_orientation_day.md`](../../../docs/levels/level_00_orientation_day.md),
built from [`level_00_orientation_day.json`](../../../docs/levels/level_00_orientation_day.json) the same way as level 01:
a generated, script-free greybox plus one level script. 2 m grid, world `x = col*2+1`, `z = row*2+1`, ground `y=0`,
office `y=6`, gym ceiling 12 m. 1 to 4 players, cannot be failed.

## Hooking it up (one line)

Add this entry to `LEVELS` in `game/main.gd`:

```gdscript
	"level_00": "res://levels/level_00/level_00.tscn",
```

Then `godot --path game -- --host --level=level_00` (clients use the same `--level`). Suggested later: the menu offers
Orientation Day on first launch and the host can skip it (design doc, last section).

![Player view at spawn](screenshots/00_player_view_spawn.jpg)
![Ground floor](screenshots/plan_ground.png)

| File | What it is |
|---|---|
| `level_00_greybox.tscn` | The level geometry, markers, gates, zones, lights, baked navmesh. No scripts. Generated, see below. |
| `level_00.tscn` | What the game loads: inherits the greybox and adds `level_00.gd`. |
| `level_00.gd` | `class_name Level00 extends World`. Builds the props from markers and runs every puzzle on the host. All state is a replicated "flag" (`set_flag` / `flag`), late joiners get one sync. |
| `tutorial_director.gd` | Walks `tutorial_steps[]`, shows Brenda's line for the current step, nudges after 25 s, plays one-off lines, the certificate. |
| `tutorial_hud.gd` | Subtitle panel with key hint, step counter, line feed, certificate. Uses the project theme. |
| `tutorial_comms.gd` | Owner-side input: ping (middle mouse), quick-chat (T), high-five with BUDDY (F), rocket pad aim, Mug blocks sprint. |
| `tutorial_prop.gd`, `tutorial_dispenser.gd` | E-to-use props (levers, buttons, cone, rope, shutter) and refilling power dispensers. |
| `level_00.json` | Runtime copy of the design JSON (`game/tests/test_level_00.gd` keeps them equal). |
| `tools/build_level_00.gd` | Generator: JSON to greybox, bakes the navmesh. |
| `tools/screenshot_level_00.gd`, `tools/shots_level_00.json` | Greybox plan renders, and a viewpoint list for `--shot-tour`. |
| `tests/` | Bot scenarios and their checker, see Testing. |

## How the 8 steps work (UX_DIRECTION section 4)

`TutorialDirector` runs on every peer and derives that peer's own progress from the replicated world (its own position,
the level flags, its own power slots), so steps 1 to 5 are per player. Each step drives the shared `Objectives` node: one
goal line, one waypoint target (the next door on the way, never a wall away), one hint chip. Brenda is colour only
(`BRENDA[]`): she never carries an instruction and never contradicts one (the old "Henchmen do not sprint" line is gone).

| # | Goal line | Hint chip | Gate | Done when (this player unless noted) |
|---|---|---|---|---|
| 1 | Reach the STAFF door | MOVE | open path | walked 5 m |
| 2 | Hop the barrier | JUMP (within 7 m) | 1 m barrier across the car park | west of the barrier |
| 3 | Beat the boom gate | HOLD TO SPRINT | the gate opens by itself when you cross the lane start, stays up 3.1 s (a sprint makes it, a jog does not). Missed: sent back to the lane start, reopens 1.5 s later; after 2 misses it stays up | past the gate |
| 4 | Badge in at the door | HOLD TO SCAN | hold-E badge reader (1.5 s) at the front door | scanned, or inside |
| 5 | Slip past Trevor | CROUCH TO HIDE (in the hallway) | Trevor patrols; caught = Time-Out Corner (5 s or rope). The lab door opens when anyone enters the trust room | in the lab |
| 6 | Take a free SHRINK sample, then Shrink, then use the vent | TAKE SAMPLE, SHRINK | 0.5 m vent, button at the end opens the gym door | vent button pressed (shared) |
| 7 | High-five BUDDY (solo) or a teammate | HIGH-FIVE A PARTNER | buzzer 10 m up; BUDDY fires you at it. A co-op pair stuck 45 s gets BUDDY too | buzzer hit (shared) |
| 8 | Grab the boss's MUG, then Get out before the roof comes down | TAKE THE MUG | 30 s (40 solo) collapse. The fire exit is wedged open by the cone (optional, by the spawn) or unlocks 12 s after the Mug is lifted | Mug carrier in the car park |

Cut (taught in level 01 with hint chips, `CaperObjectives`): intercom/quick-chat, ping, split-info levers, Stretch handle,
Doodle/Donut Doug, Swap/Simulated Steve, Grow/shutter lift, Phase, the step counter, the n/18 panel. The greybox rooms for them
stay (empty); the bay's shutter rolls up by itself when the buzzer is hit. Coach Carl and Doug are not spawned.

Also: alarm never passes 1 and falls back after 20 s; the push-bar door from the gym to Reception opens from the gym
side only. First launch only: `ColdOpen` (3 comic panels, 15 s, any key skips; never in tests).

## Where it differs from the design (gaps filled)
- **Quick-chat** and **ping** (`TutorialComms`) still work as stand-ins but no step needs them.
- **Pocket Rocket** in core fires flat; the rocket pad redirects it up at the buzzer ("aim up" in the design).
- **Stairs** are a U of two ramps with a half landing (one 6 m ramp in 8 m would be too steep for the navmesh).
- Room lights are added by `level_00.gd` after `LevelLighting` (its default rig is a night exterior).
- The tutorial steps live in `TutorialDirector.STEP_IDS` (the design JSON's 18 `tutorial_steps` are no longer read).

## Testing
```
godot --headless --path game -s res://tests/test_level_00.gd          # greybox: markers, gates, navmesh routes
game/levels/level_00/tests/run_level_00_tests.sh                       # unit + the objective scenarios below
game/objectives/tests/run_objective_tests.sh                           # ob_l1, ob_l0, ob_l0_jog (ports 20100+)
```
`ob_l0` plays the whole level with `ObjectiveBot` (`--follow-objectives`), which sees only the goal line, waypoint target and
hint chip. `ob_l0_jog` adds `--bot-no-sprint`.

## Rebuilding
```
godot --headless --path game -s res://levels/level_00/tools/build_level_00.gd
xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
  -s res://levels/level_00/tools/screenshot_level_00.gd -- "$PWD/game/levels/level_00/screenshots"
```
Lighting and performance follow level 01: no GI or post effects, about 125 boxes, shadowless omnis. FPS not measured
on real hardware here (no GPU in the build server).
