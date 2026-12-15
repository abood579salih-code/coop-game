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
  world/           level_builder.gd, slice_level.tscn, guard_setup.gd, test_warps.gd, collapse.gd, escape_*.gd
  ai/              guard AI module (GuardManager); levels/level_01/  Level 01; vfx/  power effects; ui_theme/  theme; core/sfx.gd  sounds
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

## Big Guy as built
- Files: `big_guy/big_guy.gd/.tscn` (the suit, `BigGuy`, CharacterBody3D, group `big_guy`), `big_guy_roles.gd` (pure role merging), `big_guy_rules.gd` (pure suspicion rates), `big_guy_lines.gd` (quick-chat lines), `big_guy_ui.gd` (own CanvasLayers), `greeter.gd`, `checkpoint.gd`, `keycard_reader.gd`; level `world/big_guy_lab.*` (`--level=big_guy_lab`). Tests: `test_bg_roles.gd`, scenarios `bg_four/bg_two/bg_bust` (checker `tests/check_bg_logs.gd`, picked by name prefix `bg_`).
- Boarding: the suit has an `Interactable` child "Door"; interact climbs in. Roles by boarding order Legs, Hat, Arms, Head, merged by count: 1 = all, 2 = Legs+Arms / Hat+Head, 3 = Legs / Hat / Arms+Head (deviation: Hat is the 2nd boarder in every size), 4 = one each. Exit: `drop_power` (Q), or `interact` for occupants without Arms. Roles re-merge on every change (`_apply_occupants` RPC, logged as `suit_roles`).
- Hook into Player (the only edit): `Player.suit` (BigGuy or null) and `Player.disguised`; while `suit != null`, `_physics_process` calls `suit.occupant_tick(player, delta)` and returns (no movement, actions or powers). The owner peer parks its own player at the suit socket every tick (so MoveSync replicates it); collision layer/mask are zeroed and Body/label hidden on every peer while inside.
- Control routing: Legs sends `(move, yaw)` to the host via unreliable RPC at 30 Hz (`_legs_input`); the host simulates the suit (5 m/s) and replicates position/rotation/suspicion (always) and `wobbling` (on change). Hat `ping` raycasts from its camera (host validates the role, `_apply_ping` broadcasts, marker 6 s). Arms `interact` -> `request_arms`: host picks the nearest Interactable within 4.5 m (front 240 degrees) and calls `interact` directly. Head `quick_chat`: first press highlights line 1, more presses cycle, 1.2 s of silence says it (`request_chat`). Screens: Hat sees; Legs black plus gold ping arrow and distance; Arms/Head 85% black. Everyone inside sees roles, the suspicion bar, prompts and chat lines.
- Suspicion (host, 0..100): +15/s moving (speed > 0.6) while Arms pressed interact within 1 s (any press counts, even at nothing) or a Checkpoint question is open; +8/s when the Legs input is more than 60 degrees off an active (6 s) ping; -3/s otherwise. Greeter fail +25, Checkpoint silence +20, Head line delta -10..+25. Above 50 `wobbling` (until below 45). At 100: `_bust` knocks every occupant out for 1.5 s (`Player.knock_out`), launches them outward, raises `Game.alarm_level` by 1, `Game.report_noise(pos, 30)`, logs `big_guy_busted`; the wreck re-arms after 8 s with suspicion 0.
- Guard hook (for the guard author): the suit is in group `disguised`; occupants have `Player.disguised == true` and are in group `disguised` while inside. Guards should skip nodes in that group (the suit and its occupants). Wired: `Player.get_guard_flags()` sets `GuardTarget.DISGUISED`, so guards fill suspicion at 15% (30% at alarm 1+) and never auto-chase them, instead of ignoring them outright.
- Head lines: `data/writing/big_guy_head_lines.json` if present (array or `{"lines": [...]}` of `{id, text|line, delta|suspicion_delta|suspicion}`, at least 3), else 8 built-in placeholders. The Checkpoint offers best / middle / worst third by delta, shuffled unless logging (tests: fixed order, line 1 is the best).
- Events logged (every peer unless noted): `suit_roles`, `suit_boarded`, `suit_left {busted}`, `suit_ping`, `big_guy_wobble`, `big_guy_busted`, `alarm_level`, `chat_offer`; host only: `suspicion` (1 Hz), `suspicion_add`, `arms_interact`, `arms_flail`, `greeter_demand`, `handshake_ok/failed`, `keycard_swipe`, `checkpoint_ask/answer/timeout`; `keycard_open`, `checkpoint_open`, `big_guy_goal` on every peer.
- Rough edges: bots drive the suit open-loop (scripted timings, ~1 s margins); a power that is active when boarding keeps ticking; late joiners get the occupant list but not already-open doors/barriers; one suit per level (found by group); the Hat cannot look "inside" crowds yet (just a raised third-person camera).

## Slice level as built (`--level=slice`)
- Files: `world/slice_level.gd/.tscn` (level + HUD CanvasLayer + host tick), `guard.gd/.tscn`, `collapse.gd`, `vault_prize.gd`, `escape_spot.gd` (plant), `escape_ride.gd` (base) with `escape_zipline.gd` and `escape_car.gd`. Tests: `sl_*` scenarios, `tests/check_sl_logs.gd` (own checker, selected by name in `run_tests.sh`), bots `sl_*.json`.
- Flow: street (spawn z 56) -> plant ONE escape (`EscapeSpot`, RIDE_IN only, host sets `Game.planted_escape`) -> any hero at z < -1 inside the lair switches CAPER (host polls at 5 Hz) -> `VaultPrize` interact sets `carried_id = "vault_prize"` and starts GETAWAY -> `Collapse` runs the countdown (`--collapse-seconds=N`, default 90), floor sections shake 1.2 s then fall in fixed fractions of the total (F1_Back .45, F2_Landing .50, F1_Mid .62, F2_Vault .78, F1_Hall .92) -> prize carrier within 5 m of the extraction pad (-6, 0, 42) = WON; timer 0 = LOST. Phase drops the prize (Phase quirk); it reappears where dropped.
- Rides (zipline from the lair roof, car near the lair door) are `EscapeRide`: host RPC `_begin(peer)`, the rider's own peer moves its player along the straight path each physics tick (no collisions, ignores input), the host judges arrival by replicated position. The car body is tweened on every peer and returns after 1 s.
- Guards: the ONE guard implementation is `ai/` (`GuardManager`), wired by `world/guard_setup.gd` (`GuardSetup.install(level, defs, nav, getaway_alert, max_alarm)`, node `GuardAI` + `GuardLink`). Host-only brains, 6-byte snapshots at 10 Hz, bodies are gray-box `GuardAgent`s named `Guard_<id>` (slice ids `hall/corridor/vault`, straight-line routes, no nav). Spotting starts a chase (`Game.alarm_level` >= 1), a catch is `Player.knock_out()` and alarm min 2 (max 3 in the slice, 2 in level 01), decays 1 per 20 s in CAPER (level code). Noise (`Game.noise_emitted`, radius + 2 m) = investigate. GETAWAY sends every guard to the prize. Power flags come from `Player.get_guard_flags()`: Shrunk sees at half range and 45% fill, Grown +50% range and 2x fill, Phase half visible, suit 15%. Swap and Doodle doors notify guards through group `guard_managers`. Logs: `guard_pos` (every peer, 1 Hz), host `guard_spotted/guard_caught/guard_state/guard_noise`.
- Vault shortcuts (wall at z = -10 between vault and landing): 1 m doorway behind a laser grid (x 12), vent (x -8.5, Shrink), phase wall (x -16..-12) and phase floor patch (vault floor, drops to floor 1), doodle wall (x -3..1), heavy door (x 4..7, Grow), crate beyond the laser for Swap/Stretch. Landing -> ramp -> roof -> zipline anchor.
- Test helpers: `--warps=t:x,y,z;...` teleports the LOCAL player at bot-clock time t (needs `--test-log`); `--no-guards` must be passed to every peer. Warps are `world/test_warps.gd`, shared with level 01.
- Deviations/rough edges: players who fall below y = -6 are teleported to the street (KO 5 s) so the collapse can eject you; the unplanted long way is only ~100 m and not yet hard enough for 90 s; the zipline line is a straight cable from the roof to a mast at extraction (the opposite-roof anchor is the plant spot only); late joiners do not see the prize/planted visuals until the next change; guard vision ignores Shrink/Big Guy disguise.

## Level 01 as built (`--level=level_01`)
- Files: `levels/level_01/level_01.gd` (`Level01 extends World`), `gate_switch.gd` (lever/keypad), `canister.gd` (gated `PowerPedestal`), `level_01.json` (runtime copy of `docs/levels/level_01_opening_night.json`; `test_level_01` fails if they differ), greybox scene + generator as in the folder README. Tests: `test_level_01.gd`, scenarios `l1_full` and `l1_guard` (checked by `check_sl_logs.gd`).
- Data driven from the greybox markers: every `canister` marker becomes a `Level01Canister` (street Doodle, gallery cases Shrink/Stretch behind gate `gallery_cases`, statue crown Swap with 8 m reach, vault Grow/Phase behind gate `vault_door`; DECISIONS row 7). `lever` / `keypad` markers become `GateSwitch`es that open their `target` gate on every peer (late joiners get `_sync_gates`). `escape_plant` markers become `EscapeSpot`s (`car` / `zipline`), `prize` becomes the `VaultPrize` (Centerpiece), `laser_grid` becomes a real `LaserGrid` (off at GETAWAY), `exit_zone` boxes decide WON (planted escape's zone, or `long_way`, while carrying the prize).
- Flow: street spawn -> plant ONE escape in RIDE_IN -> any hero inside a non-outdoor room (JSON rooms) = CAPER -> vault keypad -> prize = GETAWAY -> `Collapse` 90 s with the JSON times from `get_collapse_floors(10/25/40/50/70)` (gallery strips 1.2 s apart from t=70, shelves t=80) -> carrier in the exit zone = WON, timer 0 = LOST. Falling below y = -8 teleports to the street (KO 5 s).
- Not built yet: the vault code puzzle (keypad just opens), card reader and keycard, display case smashing, lockdown shutters, doorman checks, the heavy-prize carry speed (0.6x), Doodle/Heavy walls and fusion spots, EscapeRide zipline/car payoffs (the exit zone is the payoff), statue topple. The Swap canister is grabbed from the mezzanine rail by walking up to it (8 m reach) instead of Stretch.

## UI, VFX, audio as built
- Theme: `project.godot` `[gui] theme/custom` = `ui_theme/capers_theme.tres`; menu and HUD use its type variations. Menu has name, port, level dropdown (sets `Game.level_name`), Host, Join, Credits (`ui/credits.gd`, text checked against `assets/audio/CREDITS.md` by `test_credits.gd`). The HUD shows phase, alarm, planted escape and the collapse timer.
- VFX: `vfx/power_fx.gd` (`PowerFx`). Shrink/Grow/Phase play from the replicated `Player.body_scale` / `phasing` setters on every peer; Swap, Stretch, Doodle and the high-five burst/fail are sent by the host through `PowerController.rpc_fx` (cosmetic, reliable, host-checked). All skipped when headless. Run `vfx/vfx_gallery.tscn -- --stress` on the laptop to measure.
- Audio: `core/sfx.gd` (`Sfx`), static pool of 8 players, no-op headless. Hooked: power activation (`rpc_fx` with the power id), pickups, guard barks, alarm level up, siren loop during GETAWAY, collapse sections, win/lose, menu clicks. Music: menu theme in the menu, stealth loop in a level, chase loop from alarm 1 or GETAWAY (`Game._pick_music`, no cross-fade), stings on WON/LOST. Footsteps and Doodle/Stretch end sounds are in the pack but not played yet.
