# CAPERS: Architecture (read before any code work)

Godot 4.8, GDScript, Forward+. Project root is `game/`. Static typing everywhere (`var x: int`), `class_name` on reusable scripts.

## Folder layout
```
game/
  project.godot
  autoload/        Net.gd (connection + players), Game.gd (run state), Log.gd (test logging)
  core/            input_source.gd, bot_input.gd, player_input.gd, interactable.gd
  player/          player.tscn, player.gd, player_camera.gd
  powers/          power_def.gd (Resource), power_behavior.gd (base), behaviors/*.gd, defs/*.tres
  fusions/         fusion_def.gd (Resource), fusion_system.gd, behaviors/*.gd, defs/*.tres
  big_guy/         big_guy.tscn, big_guy.gd
  world/           level_builder.gd, slice_level.tscn, guard.tscn/.gd, collapse.gd, escape_*.gd
  ui/              hud.tscn/.gd, menu.tscn/.gd
  tests/           bot scripts + test scenes
tools/run_tests.sh  runs every test headless, exit 0 = all passed
```

## Networking model
- **Listen server, ENet, max 4 peers.** `Net.host(port)` / `Net.join(ip, port)`. Peer 1 is the host and is also a player.
- **Movement is owned by the owning peer** (`set_multiplayer_authority(peer_id)` on each Player; a `MultiplayerSynchronizer` replicates transform, velocity, scale, anim state). It's co-op, so feel beats anti-cheat.
- **Everything else is host-authoritative:** power pickups, fusions, doors, guards, alarms, suspicion, collapse timer, escape planting. Clients ask via `@rpc("any_peer", "call_local", "reliable")` request functions on the host; the host validates and applies, then state replicates (synchronizers or `@rpc("authority")` broadcasts).
- Players spawn through a `MultiplayerSpawner` under `World/Players`, node name = peer id.
- `Game` (autoload) holds run state: `phase` (RIDE_IN, CAPER, GETAWAY, WON, LOST), `planted_escape` (String), `collapse_time_left`, `alarm_level`. Host changes it, broadcasts via RPC.

## Input abstraction (makes headless tests possible)
- `InputSource` (base, `core/input_source.gd`): `get_move() -> Vector2`, `get_look_delta() -> Vector2`, `is_pressed(action: StringName) -> bool`, `just_pressed(action) -> bool`.
- `PlayerInput` reads real devices. `BotInput` plays a script: an Array of steps `{t: float, move: Vector2, press: [actions], look_yaw: float}` or loads one from `tests/bots/*.json`.
- Player only ever reads its `input_source`. Never call `Input.*` inside gameplay code.
- Actions (InputMap): `move_forward/back/left/right`, `look_left/right/up/down` (gamepad stick), `jump`, `sprint`, `interact`, `power_1`, `power_2`, `drop_power`, `high_five`, `ping`, `quick_chat`.
- The Player calls `input_source.poll(delta)` once per physics tick before reading. BotInput step: `{t, move: [x,y] (y=-1 forward), press: [..] (one tick), hold: [..], look_yaw: degrees (absolute, 0 = facing -Z), face_peer: id (-1 = nearest other player)}`; `move`/`hold` persist until a later step changes them.
- Interaction: owner RPCs `Player._request_interact(path)` to the host; host runs `Interactable.try_interact(player)` (can_interact + 2.5 m range, +0.75 m slack) then `interact(player)`. Revive is a `ReviveInteractable` child of every Player.
- Level scenes are loaded locally by every peer from `--level` BEFORE connecting (so spawner paths exist); the host spawns players via `World` (world/world.gd) when `Net.player_joined` fires.

## Command line (used by tests and by players)
`godot --path game -- --host --port=7777` · `--join=127.0.0.1 --port=7777` · `--name=Kiko` · `--bot=tests/bots/x.json` · `--quit-after=20` · `--test-log=/tmp/x.log` · `--level=slice`.
Headless runs write one JSON line per event to the test log via `Log.event(name, data)`; tests assert on those lines.

## Powers (data-driven)
- `PowerDef` Resource: `id: StringName`, `display_name`, `description`, `quirk`, `cooldown: float`, `duration: float`, `behavior: Script`, `color: Color`.
- `PowerBehavior` (Node, child of Player): `activate()`, `deactivate()`, `physics_tick(delta)`, `can_activate() -> bool`. Has `player` reference. Quirks live in the behavior.
- Player has 2 slots: `power_slots: Array[StringName]` (host-authoritative, synced). Activation: owner presses `power_1/2`, behavior runs locally for movement effects AND the host is told via RPC so world effects (doodled doors, swap targets) are created by the host and replicated.
- Adding a power = one `.tres` + one behavior script. No edits elsewhere.

## Fusions
- `FusionDef` Resource: `id`, `display_name`, `power_a`, `power_b`, `duration`, `behavior: Script`.
- `FusionSystem` (host) handles high-five: two players within 2 m press `high_five` within 0.5 s; if any of A's powers plus any of B's matches a recipe (order-free), both get the fusion behavior for `duration`. No match → both "fall over" for 1 s and the combo is logged as discovered-failed.

### Powers and fusions as built (deviations from the contracts above)
- `PowerController` (`powers/power_controller.gd`, child "Powers" of every Player, all peers) owns behavior instances, cooldowns and fusion state. `PowerRegistry` loads `powers/defs/<id>.tres`. Behaviors are created lazily per power id on every peer (host needs them to run `host_activate`). `PowerBehavior` gained `host_activate(aim)`/`host_tick()` (host side) next to the owner-side `activate/physics_tick/deactivate`; `toggleable` powers end when their key is pressed again. Cooldown starts when the effect ends. `aim` = `{origin, dir, pitch}` sent by the owner and sanitized by the host.
- Effect RPCs host -> owner live on the controller: `rpc_launch`, `rpc_root`, `rpc_teleport` (position only, velocity kept), `fusion_begin`. All are `any_peer` and check the sender is the host. Player replicated state: `body_scale` and `phasing` (MoveSync, owner), `carried_id` (PowerSync, host). Scaling is done on the collider, mesh, label and camera zoom, NOT the node scale (the camera rig is a child). Grown collider height is capped at 3.8 m so the 4 m Big Door fits.
- `FusionDef` has extra fields `cooldown` (between uses of the fusion action) and `rider_radius` (Elevator: bystanders within 3 m join as role `rider`). Durations: Pocket Rocket 20 s, Big Door 20 s (the doorway itself lasts 15 s), Elevator 3.5 s. A fusion runs as a `FusionBehavior` (extends `PowerBehavior`) with `role` = the recipe power the player contributed; `is_actor()` roles use the fusion by pressing the slot holding that power (Stretch launches, Doodle draws); other roles get an automatic effect on `on_start` (Shrink/Grow auto-resize, Elevator sinks). `FusionSystem` is created lazily on the host under the scene root (`FusionSystem.of(node)`); `match_recipe`/`find_recipe` are pure statics. Players holding a fusion ignore high-fives; a failed combo knocks both out for 1 s and blocks them 1.5 s.
- Noise: `Game.report_noise.rpc_id(1, pos, radius)` then the host emits `Game.noise_emitted(pos, radius)` and logs `noise`. Doodled openings and ladders register in group `doodle_openings` (meta `width`, `height`) on all peers; walls are `DoodleWall` (1 m cell grid, group `doodleable`), `phaseable`/`phase_floor` are plain body groups, `HeavyDoor` is group `heavy`, `stretchable`/`swappable` are object groups.
- Test helpers: `--give=shrink,phase` and `--carry=crate` make the player ask the host for those powers/object at spawn; the host only honors it when it is logging (`--test-log`). `tools/run_tests.sh` accepts bot specs `file.json:--extra args` and `ONLY=regex` to run a subset. It now always refreshes the import/class cache.
- Not built: lifting heavy objects (Grow only pushes `HeavyDoor`), late joiners do not see openings that were already open, ladders are implemented but have no automated test.

## Performance rules
Gray-box meshes share one material per color. Repeated props use MultiMeshInstance3D. No `get_node` in `_physics_process` (cache refs). Guards use simple raycast vision at 10 Hz, not every frame. Profile with `--print-fps` in a windowed run before merging anything heavy.

## Testing
- Unit-style tests: `game/tests/test_*.gd` extending `SceneTree`, run with `godot --headless --path game -s tests/test_x.gd`, exit code 0/1.
- Multiplayer tests: `tools/run_tests.sh` launches 1 host + up to 3 clients headless with bot scripts and `--test-log`, waits, then checks logs with a small GDScript or shell assertions.
- Every new system ships with at least one test.
