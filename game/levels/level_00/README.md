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

## How each step works

A step is done for everyone when any hero does it. The current step is the one after the furthest step done, so
skipped steps (the optional cone, a ping nobody needed) never block. Brenda's lines are the JSON's `brenda` text;
the extra lines (intercom replies, pie, Coach Carl, failure) are placeholder HR-tape copy in `TutorialDirector.ASIDES`.

| # | Step | Done when | Built as |
|---|---|---|---|
| 1 | move | someone walks 10 m from where they spawned | |
| 2 | plant (optional) | cone used | E on the cone: fire exit open for good, `Game.planted_escape = "fire_exit"` |
| 3 | jump | someone is west of the 1 m barrier | |
| 4 | sprint | someone is past the boom gate | button opens the 2.5 m skirt for 2.5 s; closing on you pushes you back; stays up once anyone is through |
| 5 | quick_chat | front door open | any quick-chat line within 4 m of the intercom; it answers |
| 6 | stealth | someone in the Trust room | Trainee Trevor (g1) patrols. Caught: walked to the Time-Out Corner, free after 5 s or when a teammate uses the rope |
| 7 | ping | Trevor pinged | ping ray passes near him: outlined through walls for 6 s for everyone |
| 8 | split_info | live lever pulled | 5 levers, live one changes every 12 s, monitor readable within ~3 m. Wrong lever: pie (1 s stagger, no alarm) |
| 9-11 | pickup, shrink, stretch | power held; vent button; ceiling handle | refilling dispensers; 0.5 m vent slot with the button at the end; the handle is a weightless `stretchable` body 5 m up |
| 12 | fusion | buzzer (10 m up) touched | co-op: Pocket Rocket fired while the shrunk hero stands on the target is aimed up at the buzzer. Solo: F next to BUDDY with Shrink or Stretch launches you; wrong samples = "???" fall over |
| 13 | doodle | Donut Doug (g3) leaves his post | draw on the easel (a `DoodleWall`, drawn from its north side, outside his cone): it becomes a snack lure |
| 14 | swap | ART button | Simulated Steve is `swappable`: swap in, press, swap out (8 s Swap cooldown) |
| 15 | grow | shutter lifted | Grown hero presses E at the shutter to hold it 2.7 m up (3 m doorway: the lifter does not fit under) |
| 16 | phase | someone in Stairwell B | shutter and fire exit are `phaseable` |
| 17-18 | prize, getaway | Mug lifted; Mug carrier in the car park | `VaultPrize` relabelled. 30 s (40 s solo), party-horn beats at t=5/10/15/22. Timer out: everyone back in the office with the Mug, try again |

Also: alarm never passes 1 and falls back after 20 s; the push-bar door from the gym to Reception opens from the gym
side only; the bay's south wall at the Big Door spot is a 6x6 doodleable wall (The Big Door shortcut works there).

## Where it differs from the design (gaps filled)
- **Quick-chat** is not in the core game for normal players yet, so `TutorialComms` has a stand-in: each T press says the
  next of four lines. Replace with the real wheel when it lands (one call site, `_req_chat`).
- **Ping** likewise is tutorial-local (only the Big Guy has one in core).
- **Pocket Rocket** in core fires flat; the rocket pad redirects it up at the buzzer ("aim up" in the design).
- **Stairs** are a U of two ramps with a half landing (one 6 m ramp in 8 m would be too steep for the navmesh).
- **Doug's easel** sits 7 m west and 6 m north of him so you can draw from outside his cone.
- **The pie** staggers (roots) for 1 s instead of knocking out, so it shows even right after a revive.
- **Elevator** spot is only a marker; the stairs "slide" at t=10 is a line, not a geometry change.
- Room lights are added by `level_00.gd` after `LevelLighting` (its default rig is a night exterior).

## Testing
```
godot --headless --path game -s res://tests/test_level_00.gd          # greybox: markers, gates, navmesh routes (run_tests.sh picks it up)
game/levels/level_00/tests/run_level_00_tests.sh                       # needs the main.gd line above
```
`run_level_00_tests.sh` runs two bot scenarios on localhost: `l0_course` (host plays all 18 steps with warps, a client
joins late and must see the state) and `l0_doug` (guards on: a drawn donut pulls Doug off his post). Bot scripts are
generated by `tests/make_l0_bots.py`. Test-only flags: `--trust-live=N` fixes the live lever (needs `--test-log`).
To fold them into `tools/run_tests.sh`, call this script at its end.

## Rebuilding
```
godot --headless --path game -s res://levels/level_00/tools/build_level_00.gd
xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
  -s res://levels/level_00/tools/screenshot_level_00.gd -- "$PWD/game/levels/level_00/screenshots"
```
Lighting and performance follow level 01: no GI or post effects, about 125 boxes, shadowless omnis. FPS not measured
on real hardware here (no GPU in the build server).
