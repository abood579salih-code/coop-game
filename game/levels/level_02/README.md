# Level 02 "Borrowed Time": greybox

Blockout of Madame Minute's clock-tower manor, generated from [`docs/levels/level_02_borrowed_time.json`](../../../docs/levels/level_02_borrowed_time.json)
(design: [`level_02_borrowed_time.md`](../../../docs/levels/level_02_borrowed_time.md)). 44 x 30 cells of 2 m, world
`x = col*2+1`, `z = row*2+1`; ground `y=0`, upper `y=6`, roof `y=12`. Building rows 0 to 23, street and tram yard rows 24 to 29.
Built the same way as level 01 (copy its patterns when you change anything).

| File | What it is |
|---|---|
| `level_02_greybox.tscn` | The level. Plain nodes only, no scripts, so it opens anywhere. Generated, see below. |
| `level_02.tscn` | What the game loads: inherits the greybox and adds `level_02.gd`. |
| `level_02.gd` | `class_name Level02 extends World`. `set_gate_open`, `get_collapse_floors(t)`, the playable loop, guard time scaling. `level_02.json` is its runtime copy of the design JSON (the test keeps it equal to the docs file). |
| `time_zones.gd` | `class_name Level02TimeZones`: `scale_at(pos)`, `set_room_scale(id, s)`, `scale_changed` signal. |
| `canister.gd`, `gate_switch.gd`, `plant_spot.gd` | `Level02Canister`, `Level02GateSwitch`, `Level02PlantSpot` (level 01's, retargeted to `Level02` and the tram / balloon). |
| `tools/build_level_02.gd` | Generator. Reads the JSON, writes `level_02_greybox.tscn`, bakes the navmesh. |
| `tools/screenshot_level_02.gd` | Renders the images in `screenshots/`. |
| `../../tests/test_level_02.gd` | Headless test, picked up by `tools/run_tests.sh`. |

![Cutaway](screenshots/cutaway.png)
![Ground floor](screenshots/plan_ground.png)
![Upper floor](screenshots/plan_upper.png)
![Roof and clock tower](screenshots/plan_roof.png)

Floor tints show the time zones: blue = Slow Parlour (0.5x), orange = Sprint Hall (2x), white = Stopped Ballroom (0x).

## Loading it from the core game
`game/main.gd` has no `level_02` entry yet (another stream owns that file). Add one line to `LEVELS`:

```gdscript
const LEVELS: Dictionary = {
	# ...
	"level_02": "res://levels/level_02/level_02.tscn",
}
```
Then `godot --path game -- --host --level=level_02` (clients need the same `--level`). Checked with that line added locally:
the host spawns on the street (cell `[2,27]`), guards start, no script errors, headless and under xvfb.

**Art pass:** `LevelDressing` / `DressProfiles` / `LevelLighting` have no `level_02` case. Unknown names do not crash: dressing
falls back to `GenericProfile` (it found 0 bodies to re-skin, so the greybox shows as is) and the lighting rig uses its
default. To dress it later add a `"level_02"` case to the three `match` statements (`level_dressing.gd`, `dress_profiles.gd`,
`level_lighting.gd`). `Zones/Rooms` carries room ids and names for a room-keyed profile like level 01's.

## Node layout
```
Level02 (Level02 / World)
  Nav (NavigationRegion3D, baked)
    Geometry/Ground, Geometry/Upper, Geometry/Roof   floors, walls, lintels, rails, stairs, fence, tower walls
    Props                                            pedestals, bus shelter, van, MinuteHand, bell + beam, tram, balloon
  Gates        closed things the game opens (not part of the navmesh)
  Hazards      MinuteHandZone, KillPlane
  Players, Spawner, SpawnPoints                      what World expects (S0..S3 on the street, cells [2..5,27])
  Markers      every JSON marker by id, prize (spare_minute), holding_cell
    Connections   one Marker3D per door/stair/hoist/shaft/fence id from the JSON
    Ladders       Ladder_hoist (Area3D)
  Canisters    Canister_<power> x 8
  Guards       g1..g8, each with Start and (if it patrols) Patrol
  Zones        Rooms, TimeZones, Exits, Collapse, LairBounds
  Lighting     Env, Moon, room lights, Spot_spare_minute
```
Everything is found by **group** and carries the JSON fields as **metadata** (`node.get_meta("power")` and so on).

| Group | Node type | Useful metadata |
|---|---|---|
| `spawn_point` | Marker3D | `index` |
| `canister` | Marker3D | `power`, `gate`, `where`, `floor` |
| `prize`, `objective` | Marker3D | `carry_speed_mult`, `name` |
| `lever`, `keypad` | Marker3D | `id`, `target` (clock_reset has none) |
| `escape_plant` | Marker3D | `escape` (`night_tram` / `gala_balloon`) |
| `fusion_spot` | Marker3D | `fusion` |
| `eta_tv`, `regulator_cradle`, `regulator_bob`, `mantle_clock`, `vault_clock`, `stall`, `stall_item`, `gear_brake`, `big_guy_suit`, `extraction`, `hazard`, `prop` | Marker3D | the JSON marker (`zone`, `stall`, `true_eta`, ...) |
| `connection` | Marker3D | `id`, `type`, `a`, `b` |
| `ladder` | Area3D | `bottom_y`, `top_y` |
| `gate` | StaticBody3D | `gate_id`, `gate_type`, `start_open`, `opened_by` |
| `guard_spawn` | Node3D | every guard field (`name`, `behavior`, `speed_mps`, `loops_before_reverse`, `wait_s`, ...) |
| `patrol_path` | Path3D | `loop`, `speed_mps`, `wait_s_by_index`, `behavior` |
| `patrol_point` | Marker3D | `guard`, `index`, `wait_s` |
| `exit_zone` | Area3D | `escape` (`night_tram` / `gala_balloon` / `long_way`), `needs_plant` |
| `collapse_zone` | Area3D | `t`, `event`, `floor_group`, `time_scales` (on the shuffle entries) |
| `collapse_floor_t10/25/40/50` | StaticBody3D | strips carry `strip_order` |
| `room_zone` | Area3D | `id`, `display_name`, `outdoor` |
| `time_zone` | Area3D | `room_id`, `time_scale` (1.0 unless the JSON room says otherwise), `display_name` |
| `sweeper` | Node3D | `arm_length_m`, `period_clock_s` (child `Arm` is the one mesh) |
| `bell`, `tram`, `balloon` | MeshInstance3D | visual props for the t=55/65, t=68 and t=72 beats |
| `sweeper_zone`, `kill_plane`, `lair_bounds`, `holding_cell` | Area3D / Marker3D | |
| `floor` | StaticBody3D | |

Markers with a small coloured mesh child called `Proxy` are placeholders. Areas use mask 1 and are not monitorable.

### Gates
`front_door` (starts open; the shutter closes at collapse t=0), `lobby_window`, `d_lobby_cells`, `vault_door` (Midnight Door),
`inner_door` (Hour Safe), `exit_door`, `platform_gate`, `yard_fence`. `Level02.set_gate_open(id, true)` hides the gate and
disables its collision locally. Each gate's `opened_by` meta says what opens it today:

| Gate | Opened by now |
|---|---|
| `vault_door` | `Switch_cradle_normal` at the Grand Hall cradle (stand-in for the vault clock + regulator bob) |
| `inner_door` | `Switch_k_inner` keypad in the vault (stand-in: no 3-digit code check) |
| `exit_door`, `yard_fence`, `platform_gate`, `lobby_window` | the collapse starting (phase GETAWAY) |
| `front_door` | open at start, closes at collapse start |
| `d_lobby_cells` | nothing yet (the Time-Out Room is not used, a caught hero is just knocked out) |

Ordinary doors and the lockdown shutters (`d_hall_lobby`, `d_mezz_ward`) are open doorways with a `connection` marker.

### Guards and navmesh
Same as level 01: waypoints are the JSON route cells, the navmesh (agent radius 0.5, height 2, slope 40) covers all three
floors, the stairs, the street, the tram yard and the roof, and gates are left out of the bake. `test_level_02` walks it from
spawn to every canister, both plants, the three brakes, the inner safe and all three exits.

## Time zones
`time_zones.gd` is a child node of the level (`Level02.time_zones`, also in group `time_zones`). It reads the 21 `time_zone`
Areas once. **Players are exempt.** The rest of the world asks it:

```gdscript
var tz: Level02TimeZones = Level02TimeZones.of(self)          # finds the level's instance from any node in the tree
position += velocity * delta * tz.scale_at(global_position)   # anything that moves or falls
lifetime_left -= delta * tz.scale_at(global_position)         # timers, hazards, Doodle lifetimes (20 s drawn in 0.5x)
var real_s: float = tz.duration_for(global_position, 20.0)    # 40.0 in the Parlour, 10.0 in the Sprint Hall, INF if 0x
```
`scale_at(pos)`: 0 stopped, 0.5 slow, 1 normal, 2 fast, 4 the Sprint Hall at collapse t=15. `room_at(pos)` names the zone
(Grand Hall zone is 11.4 m tall so the shaft column has an answer; where zones overlap the higher floor wins). A prop carried
through a doorway simply gets a different answer on its next call. `set_room_scale(id, s)` changes a room for everyone and
emits `scale_changed(room_id, scale)`; `reset()` restores the JSON speeds. Doodles, props, doors and timers are not built yet
and should poll as above (or connect to `scale_changed` for events such as Frank thawing).

**Guards** (`Level02._apply_guard_time`, host, every physics frame, no edit to `game/ai`): each brain gets its own copy of the
`GuardConfig`, and every frame its numbers are the design values scaled by the zone it stands in: patrol and chase speed and
turn rate x s; reaction time, double-take, search and gloat times and patrol waits / head-sweep period / s; suspicion gain,
hearing gain and decay x s. At s = 0 the guard is stunned (still and blind) until the room thaws. Per-behaviour extras read
`GuardBrain._wp` / `_wait_left` / `_blind_left` / `_set_dest` (private fields, read and written from the level script):
`doze_patrol` (Sid is blind while he waits), `patrol_reverse` (Dave reverses after `loops_before_reverse` laps with a 5 s
head scratch), `frozen` (Frank is simply the 0x zone, thaws when the collapse shuffle or a drag moves him out), `static` (Tick).
Limits: waits already running keep their old length until the next waypoint, and the brain's internal bark / bark-cooldown and
blind-window clocks still run at 1x.

## Collapse (75 s, from `run_rules.collapse_seconds`)
`Collapse` drives the floors (as level 01); `Level02._run_time_events` drives the room speeds from the JSON `time_scales`
entries on every peer (both scale with `--collapse-seconds`).

| t | Built as |
|---|---|
| 0 | siren (core), `front_door` shutter closes, `exit_door` / `yard_fence` / `platform_gate` / `lobby_window` open, every guard runs to the Spare Minute |
| 10 | `collapse_floor_t10`: 3x3 tiles round Grow and Phase in the vault (their canisters fall with them). The safe-to-exit column stays |
| 15 | time shuffle 1: `slow_parlour` 1.0, `ballroom` 1.0 (Frank thaws), `sprint_hall` 4.0 |
| 25 | `collapse_floor_t25`: East Landing gap, rows 15 to 16, full width |
| 30 | time shuffle 2: `grand_hall` 0.5, `mezzanine` 0.5, `sprint_hall` 1.0 |
| 40 | `collapse_floor_t40`: Gala Wardrobe in 8 north-south strips, one per second (`strip_order`). The Study cuckoo is not built |
| 50 | time shuffle 3: `mail_room` 2.0, and `collapse_floor_t50`: Mail Room floor in 11 strips, one per 0.5 s (twice as fast) |
| 55 / 65 | tower 0.0 / 1.0. The `bell` group (beam + bell) is a static visual: it does not hang or fall yet |
| 68, 70, 72 | tram leaves, chandelier / Minute Hand snap, balloon cuts loose: zones and props exist (`tram`, `sweeper`, `balloon`), no animation |
| 75 | the core game's LOST timer; escaping with the prize before that is a win |

## Powers, plants, prize and exits
- **Canisters:** Doodle, Shrink, Stretch, Swap, Grow and Phase are real `Level02Canister`s (Grow and Phase need `vault_door` open).
  **Speed and Rewind do not exist yet** (no `PowerDef`), so their markers keep the coloured `Proxy` cylinder (Sprint Hall carousel
  `[38,5]`, Ballroom tray `[5,17]`) and nothing spawns. Timing gates (music box lid, carousel, belt, cuckoo) are not built: those canisters are free.
- **Plants:** `SpotTram` at `[28,27]` and `SpotBalloon` at the West Roof `[8,12]` (`Level02PlantSpot`, one plant only, RIDE_IN only).
  `Game.planted_escape` is `"tram"` or `"balloon"`. The balloon spot is on the roof, so reach it with the hoist (a Doodle ladder / Stretch, the hoist
  is only a climb volume) or the roof stair.
- **Prize:** `VaultPrize` at the Spare Minute `[37,2]` in the Hour Safe. Lifting it starts GETAWAY.
- **Exits:** `Exit_night_tram` (needs the tram plant), `Exit_gala_balloon` (needs the balloon plant), `Exit_long_way` (west end of the street, no plant).
  A hero carrying the prize inside one wins. Entering any manor room moves RIDE_IN to CAPER (the open roof and the street do not count, the clock tower does).
- Falling below `y=-8` teleports to spawn and knocks the hero out for 5 s, like level 01.

## Lighting and performance
Night scene for 100+ FPS on an RTX 4060 laptop: flat colour background, constant ambient, one shadowed moon with two cascades,
one shadowed spotlight over the Spare Minute, 23 shadowless omni lights with tight ranges (zone-tinted: blue Parlour, orange
Sprint Hall, white Ballroom). No SDFGI, SSAO, SSR, volumetric fog or glow. All lights static. **205 collision boxes** (floors,
walls, rails, ramps, props, gates) sharing **17 materials** and a handful of shared box meshes, plus about 20 visual-only meshes
(proxies, TVs, bell, tram, balloon). Navmesh about 600 polygons. Not measured on real hardware (built on a server without a GPU), so
run `--print-fps` on the laptop once.

## Where the greybox differs from the design
- **Stairs.** `stairs_main` (2x2) is a straight 4 m wide ramp that starts 4 m south of the Grand Hall's row 9 and climbs south
  through its hole to the mezzanine (36.9 degrees, the rect is too small for a stair). `stairs_back` and `stairs_east` are
  U stairs inside their rects like level 01's back stair. `stairs_roof` is one 4 m wide ramp on the mezzanine, cols 30 to 31, rising
  north through the roof hole `[30,1,31,2]` (it starts at row 5, not in the upper rect `[29,1,30,2]`, which would be too steep).
- **Midnight Door / Hour Safe** open from the cradle switch and the keypad (see Gates): no vault clock, no code.
- **Roof** is one slab over the whole footprint (the roof map shows the same: outdoors everywhere). The tower is a 6 m wall ring
  with two doors, a shaft rail, and no ceiling. Building walls are 5.85 m (top hidden in the slab above) and 2 m thick, like level 01.
- **Hoist:** a ladder volume on the south wall (`Ladder_hoist`, x 12 to 14), 12 m, with a gap in the roof parapet at the top.
  Nothing climbs it yet (the core game only uses drawn Doodle ladders).
- **Vault floor (t=10)** drops only the tiles round the two pedestals so the exit door stays reachable. **Mail Room (t=50)** floor
  falls in strips, my reading of "the floor falls twice as fast".
- **Minute Hand** is a static mesh at 35 degrees; it does not rotate and has no collision (`sweeper` group, one mesh).
- ETA TVs are a post and a screen mesh, no wall mount, no display.
- Yard fence is a 3 m tall, 0.4 m thick wall along column 33 with the gate gap at `[33,27]`.

## Not built yet (markers and stubs only)
- **Powers:** Speed, Rewind and the Echo Army fusion (only the `echo_pad` marker exists). Pocket Rocket and Elevator pads are markers too.
- **Villain ETA clock:** no countdown, no TV display, no chimes, no Madame arrival, no **Monologue** or mood. The nine `eta_tv` markers are placeholders.
- **Stall jobs:** `stall`, `stall_item` and `gear_brake` markers only (cones, phone, cake tube, tower brakes).
- **Vault clock + regulator bob:** `vault_clock`, `regulator_bob`, the four `regulator_cradle` markers and the `clock_reset` lever exist; the bob does not carry, the clock does not run.
- **Mantle clocks** do not chime; no vault code, no per-run random digits.
- **Time-zone consumers:** doors, doodles, falling props and the Minute Hand do not read `Level02TimeZones` yet (only guards do).
- Big Guy suit at the front door (Tick's "What time is it?"), the Time-Out Room jail, lockdown shutters, plant mini-games (cones, bellows, brake plate) and the hoist counterweight.
- Alarm effects specific to this level (alarm 2 ETA penalty, flashing digits).

## Rebuilding
```
godot --headless --path game --import        # first time only
godot --headless --path game -s res://levels/level_02/tools/build_level_02.gd
godot --headless --path game -s res://tests/test_level_02.gd
xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1600x900 \
  -s res://levels/level_02/tools/screenshot_level_02.gd -- "$PWD/game/levels/level_02/screenshots"
```
The generator overwrites `level_02_greybox.tscn`, so change the JSON or the generator, or do hand edits in `level_02.tscn`.
If you change `docs/levels/level_02_borrowed_time.json`, copy it over `level_02.json` (the test fails until they match).
