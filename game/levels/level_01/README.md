# Level 01 "Opening Night": greybox

Blockout of The Collector's museum, generated from [`docs/levels/level_01_opening_night.json`](../../../docs/levels/level_01_opening_night.json)
(design: [`level_01_opening_night.md`](../../../docs/levels/level_01_opening_night.md)). 2 m grid, world `x = col*2+1`, `z = row*2+1`,
ground `y=0`, upper `y=6`, roof `y=12`.

| File | What it is |
|---|---|
| `level_01_greybox.tscn` | The level. Plain nodes only, no scripts, so it opens anywhere. Generated, see below. |
| `level_01.tscn` | What the game loads: inherits the greybox and adds `level_01.gd`. |
| `level_01.gd` | `class_name Level01 extends World`. `set_gate_open`, `get_collapse_floors(t)`, and the playable loop (see `docs/ARCHITECTURE.md`, "Level 01 as built"). `level_01.json` is its runtime copy of the design JSON. |
| `tools/build_level_01.gd` | Generator. Reads the JSON, writes `level_01_greybox.tscn`, bakes the navmesh. |
| `tools/screenshot_level_01.gd` | Renders the images in `screenshots/`. |
| `../../tests/test_level_01.gd` | Headless test, picked up by `tools/run_tests.sh`. |

![Cutaway](screenshots/cutaway.png)
![Ground floor](screenshots/plan_ground.png)
![Upper floor](screenshots/plan_upper.png)

## Loading it from the core game

The scene root extends `World` and already has `Players`, `Spawner` and `SpawnPoints` (S0 to S3 on Gala Street), so players
spawn exactly as in `test_level`. `game/main.gd` has the `level_01` entry now (shown here for reference):

```gdscript
const LEVELS: Dictionary = {
	# ...
	"level_01": "res://levels/level_01/level_01.tscn",
}
```

Then `godot --path game -- --host --level=level_01` (clients need the same `--level`). Checked with that line added locally:
the host spawns and lands on the street.

## Node layout

```
Level01 (Level01 / World)
  Nav (NavigationRegion3D, baked)
    Geometry/Ground, Geometry/Upper, Geometry/Roof   floors, walls, lintels, rails, stairs
    Props                                            statue, pedestals, desk, monitors, van, shelves, fire escape
  Gates        closed things the game opens (not part of the navmesh)
  Hazards      LaserGrid, KillPlane
  Players, Spawner, SpawnPoints                      what World expects
  Markers      levers, keypad, card reader, keycard, plant spots, fusion spots, centerpiece, holding_cell
    Connections   one Marker3D per door/shutter/vent/stair/ladder id from the JSON
    Ladders       climb volumes (Area3D)
  Canisters    Canister_<power>
  Guards       g1..g6, each with Start and (if it patrols) Patrol
  Zones        Rooms, Exits, Collapse, LairBounds
  Lighting     Env, Moon, room lights, Spot_centerpiece
```

Everything is found by **group**, and carries the JSON fields as **metadata** (`node.get_meta("power")` and so on).

| Group | Node type | Useful metadata |
|---|---|---|
| `spawn_point` | Marker3D | `index` |
| `canister` | Marker3D | `power`, `gate`, `where` |
| `prize`, `objective` | Marker3D | `carry_speed_mult`, `name` |
| `lever`, `keypad`, `card_reader`, `keycard`, `code_display` | Marker3D | `id`, `target` |
| `escape_plant` | Marker3D | `escape` (`getaway_car` / `zipline`) |
| `fusion_spot` | Marker3D | `fusion` |
| `connection` | Marker3D | `id`, `type`, `a`, `b` |
| `ladder` | Area3D | `bottom_y`, `top_y` |
| `gate` | StaticBody3D | `gate_id`, `gate_type` |
| `guard_spawn` | Node3D | every guard field (`name`, `behavior`, `speed_mps`, `look_sweep_deg`, ...) |
| `patrol_path` | Path3D | `loop`, `speed_mps`, `wait_s_by_index` |
| `patrol_point` | Marker3D | `guard`, `index`, `wait_s` |
| `exit_zone` | Area3D | `escape`, `needs_plant` |
| `collapse_zone` | Area3D | `t`, `event`, `floor_group` |
| `collapse_floor_t10/25/40/50/70` | StaticBody3D | gallery strips: `strip_order` |
| `room_zone` | Area3D | `id`, `display_name`, `outdoor` |
| `laser_grid`, `kill_plane`, `lair_bounds`, `holding_cell` | Area3D / Marker3D | |
| `statue`, `giftshop_shelf`, `floor` | StaticBody3D | |

Markers with a small coloured mesh child called `Proxy` are placeholders: replace them with the real canister, lever,
truck and Centerpiece scenes at the marker's position. Areas use mask 1 and are not monitorable.

### Gates
`dock_shutter`, `vault_door`, `d_lob_cells`, `turnstile`, `skylight`, `giftshop_window`, and `gallery_cases` (both display
cases). `Level01.set_gate_open(id, true)` hides the gate and disables its collision locally; the host should call it from
the lever/keypad/card code and replicate it. Ordinary doors, the front door and the lockdown shutters are open doorways
with a `connection` marker; spawn the shutter at the marker when it drops.

### Guards and navmesh
Patrol waypoints are the JSON route cells. Guards should walk between them with a `NavigationAgent3D`, because straight
lines between waypoints cut wall corners. The navmesh (agent radius 0.5, height 2, slope 40) sits about 0.5 m above the
floor and covers both floors, both stairs, the street, the terrace and the roof. Gates are left out of the bake, so the
mesh runs through closed doors and the guard code decides what is passable. The map takes a few frames to sync after the
level enters the tree.

### Collapse
Each `collapse_zone` has `t` and `floor_group`. At that time, free (or drop) the bodies in the group:
`get_collapse_floors(10)` vault tiles around the two pedestals, `25` the Laser Hall gap, `40` the security office ceiling,
`50` the west and south mezzanine, `70` the gallery strips in `strip_order`. `t=60` (statue) and `t=80` (shelves) are
prop groups. After removing floors, rebake or disable the navmesh region if guards are still moving.

## Lighting and performance
Night scene built for 100+ FPS on an RTX 4060 laptop: flat colour background, constant ambient, one shadowed moon with
two cascades, one shadowed spotlight on the Centerpiece, and 18 shadowless omni lights with tight ranges. No SDFGI, SSAO,
SSR, volumetric fog or glow. About 175 boxes sharing 15 materials and a handful of meshes. All lights are marked static,
so a LightmapGI bake is possible later. The frame rate has not been measured on real hardware here (this was built on a
server without a GPU), so run `--print-fps` on the laptop once.

## Where the greybox differs from the design
- **Atrium stair.** The design puts the stair, the mezzanine walkway and the terrace door in the same cells. The stair is
  now one ramp up the west column (starting one cell north, at `[24,14]`), and the east column stays a walkway to the
  terrace door. Guard g5's waypoint `[24,17]` moved to `[25,16]`.
- **Back stair.** A U of two ramps inside its rect, with the well carved out of the solid block above the gallery.
- **Back alley.** The "long way" leaves by the gift shop window, which faced nothing. There is now a window at `[30,0]`
  and a 4 m alley round the north and east sides to the street. `Exit_long_way` is the east end of the street.
- **Staff partition.** The turnstile sat alone mid-lobby, so a 2.2 m partition crosses the lobby on row 13 with the
  turnstile as its only gap.
- **Terrace to roof ladder** on the vault's south wall, since the fire escape lands on the terrace.
- Walls are one cell (2 m) thick, as the grid implies.

## Rebuilding
```
godot --headless --path game --import        # first time only
godot --headless --path game -s res://levels/level_01/tools/build_level_01.gd
godot --headless --path game -s res://tests/test_level_01.gd
xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
  -s res://levels/level_01/tools/screenshot_level_01.gd -- "$PWD/game/levels/level_01/screenshots"
```
The generator overwrites `level_01_greybox.tscn`, so change the JSON or the generator, or do hand edits in `level_01.tscn`.
