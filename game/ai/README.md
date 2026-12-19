# Guard AI (`game/ai/`)

Self-contained guard module: patrol from level data, vision cone, hearing, a suspicion meter, investigate / chase / search / return states, reactions to powers, and bark hooks. Host-authoritative per `docs/ARCHITECTURE.md`. It touches no other game script; you wire it in with the few lines below.

## Files
| File | What it is |
|---|---|
| `guard_manager.gd` | `GuardManager` (Node). The only thing you add to a scene. Ticks all guards on the host, syncs to clients. |
| `guard_brain.gd` | `GuardBrain` (RefCounted). One guard's state machine and suspicion. No nodes, so it unit-tests headless. |
| `guard_perception.gd` | Static cone / range / hearing maths. |
| `guard_target.gd` | `GuardTarget`: what a guard knows about one hero (position, speed, power flags). |
| `guard_data.gd` | Reads the `guards` array of `docs/levels/*.json` into guard defs. |
| `guard_nav.gd` | Grid A* per floor, built from the level's `rooms` + `connections`. |
| `guard_barks.gd` | Bark ids and placeholder lines. |
| `guard_agent.gd` | Gray-box body with `?` / `!` and subtitle labels. Replaceable. |
| `guard_config.gd` | `GuardConfig` Resource with every tunable. |

## Wiring it into a level
Done for you by `world/guard_setup.gd` (`GuardSetup.install`, used by the slice and Level 01); the snippet below is what it does (every peer runs this, same as level loading).

```gdscript
var guards := GuardManager.new()
guards.name = "Guards"                 # same path on every peer, e.g. World/Guards next to World/Players
world.add_child(guards)
guards.setup_from_level(level_dict)    # the parsed level JSON; or guards.setup(defs, nav) with hand-made defs

# host only:
Game.alarm_level_changed.connect(func(l: int) -> void: guards.alarm_level = l)
guards.player_spotted.connect(func(_g: StringName, _peer: int) -> void: Game.set_alarm_level(maxi(Game.alarm_level, 1)))
guards.player_caught.connect(func(_g: StringName, peer: int) -> void: players.get_node(str(peer)).knock_out())

# every peer (audio / subtitles):
guards.bark.connect(func(guard_id: StringName, bark_id: StringName, line: String) -> void: pass)
```
That is all for patrol, sight, sound and chase. Guards find heroes under `../Players` by default (`players_root`).

## Telling guards about powers
Guards read a `GuardTarget.flags` bitmask per hero. Out of the box the manager guesses Shrunk / Grown from the player's scale and Downed from `knocked_out`. For the rest, either give `Player` a `get_guard_flags() -> int` method, or replace `guards.target_provider` with your own `Callable() -> Array[GuardTarget]`.

| Power | Flag / call | What guards do |
|---|---|---|
| Shrink | `SHRUNK` | Seen at half the distance, suspicion fills at 45%, footsteps carry 30% as far. Barks `spotted_shrunk`, `lost_shrunk`. |
| Grow | `GROWN` | Seen 50% further, fills 2x faster, footsteps twice as loud. Bark `spotted_grown`. |
| Stretch | `STRETCHED` | Fills 25% faster. Bark `spotted_stretch`. |
| Phase | `PHASED` | Half visible while active. Walls block sight as usual, so phasing through one breaks the chase; the guard runs to the last spot, searches, barks `lost_phase`. |
| Swap | `guards.notify_swap(peer_a, peer_b)` | A guard chasing either hero freezes for a 1.3 s double take (`swap` bark), then chases whoever it can still see. |
| Doodle | `guards.add_lure(pos, &"snack" or &"door", linger_s)` | Guards who see it walk over and stare. A guard whose data has `"likes": ["snack"]` stares twice as long. |
| Big Guy suit | `DISGUISED` | Fills at 15% (30% at alarm 1+), never auto-chased in lockdown. Bark `spotted_disguise`. |
| Any loud act | `guards.emit_noise(pos, radius_m, strength)` | Guards in radius on that floor investigate. Use for smashed cases, Grow lifting the shutter, a dropped prize. |

Also: `guards.stun_guard(id, seconds)`, `guards.nav.set_cell_solid(floor_y, cell, solid)` when a shutter drops or a Doodled door opens a wall, `guards.get_guard(id)` to read `state` / `suspicion` (valid on clients too, for a HUD meter).

## Behaviour summary
- Suspicion 0..1 per guard. Seeing a hero fills it (faster when close, slower when the hero stands still). 0.35 = walk over and look (`INVESTIGATE`), 1.0 = `CHASE` after a 0.45 s "!" beat. It drains after 1 s of nothing.
- Sprinting is heard at 9 m and walking at 3 m, through walls, same floor only. Sound alone tops out at 0.7, so it never starts a chase.
- Chase speed is 6.6 m/s: faster than a walking hero (6), slower than a sprinting one (9). After 4 s without sight the guard searches for 4 s, then walks back to its route.
- Within 1.3 m of a visible hero the guard emits `player_caught` and gloats for 2 s. What "caught" means is the game's call.
- Alarm 1: +25% speed, +30% view range. Alarm 2: chase on sight. (From level 01's `alarm` table.)
- Static guards (empty `route`) sweep their head by `look_sweep_deg` over `look_period_s`.

## Perception (redesign, step 1)
Per sighting: 3 rays (head / chest / feet) only for targets already in a zone, exposure 0 / 0.35 / 0.7 / 1.0 by hits (`in_cover` blocks chest and feet). Zones: focus 30 deg half-angle to `view_range` x1.0, peripheral 85 deg to 9 m x0.3 and only for a hero moving > 0.5 m/s, proximity `close_range` 1.5 m all round x0.5. Falloff 1.0 to 3 m then linear to 0.2 at max range. Motion: still 0.5, crouch 0.8, walk 1.0, sprint 1.6. 0.6 s grace of continuous sighting before suspicion fills (skipped once at 0.35+). 0.35: head turns (`GuardBrain.look_yaw_offset`, host only), body follows 0.4 s later, bark `huh`. 0.70: stops and steps toward the last seen spot, bark `someone_there`. The floor wedge is debug only (`--show-cones`); normally a faint additive flashlight beam shows at suspicion >= 0.35. All numbers are `GuardConfig` exports.

## Level data
Uses the `guards` array as written in `docs/levels/README.md`. Optional extra keys per guard: `facing_deg` (0 = north / -Z, default 180), `sneeze_period_s` + `sneeze_s` (a blind window, e.g. Doorman Dale: 30 and 2), `likes` (e.g. Monitor Mo: `["snack"]`), `show_cone` (bool, default `true`; `false` hides that guard's floor wedge while the suspicion meter and `?` / `!` marks stay, e.g. for the tutorial guard).

**Vision cone drawing.** The wedge is clipped against walls: 17 rays from the eye along the fan edges, same `los_mask` (layer 1) as perception LOS, at 5 Hz per guard, staggered, only while the cone is visible; radii go to a shader array uniform, so no mesh is rebuilt. Heroes (`CharacterBody3D`) do not clip it. The drawn length is `min(view_range, GuardConfig.cone_draw_range)`, default 9, so the default `view_range` of 14 is drawn shorter than the real detect range. Set `cone_draw_range` to 14 for an exact match. Guards stay on their own floor and walk through `door`, `front_door`, `turnstile`, `vault_door` and `stairs` cells only.

## Networking
Only the host runs brains. Clients receive one unreliable RPC at 10 Hz with 6 bytes per guard (x, z, yaw, state + suspicion), skipped while nothing changes, plus a reliable RPC per bark. Clients interpolate. Six guards cost about 0.4 kB/s per client.

## CPU cost
Movement is a few float ops per guard per tick. Perception runs at 10 Hz per guard, staggered across frames, and only raycasts for heroes already inside range and cone. The test measures 200 guards + 4 heroes at roughly 0.4 to 0.6 ms per physics tick on one slow cloud core (about 2 to 3 microseconds per guard), without raycasts. Level 01 has six guards.

## Tests
`game/tests/test_guard_ai.gd`, picked up by `tools/run_tests.sh`. Covers data loading, patrol and waits, the cone, walls, decay, each power's multipliers, the chase / lose / search / return cycle, catching, hearing, alarm levels, Swap, lures, the sneeze window, pathing through doors, snapshot encode / decode and the CPU budget. If `docs/levels/level_01_opening_night.json` exists it also walks all six real guards for a minute.

Not covered yet: the two RPCs between real processes (needs the manager placed in a level, which is the main thread's code), and the default raycast line of sight against real level geometry.
