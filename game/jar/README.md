# The Display Jar and the Villain's Pet (`game/jar/`)

Being downed is no longer staring at the floor. A knocked-out hero appears inside the villain's glass display jar (brass plaque: **SLIGHT WEAR**) and steers the villain's **pet** around the level: the Collector's cat, a goldfish bowl on wheels, or a robot vacuum. Teammates smash the jar (hold interact 1.5 s) or use the existing revive. The pet wanders home and naps in its bed.

![room](../../docs/screenshots/jar/jar_room.png)

| Jar | Cracking | Cat | Goldfish | Vacuum |
|---|---|---|---|---|
| ![](../../docs/screenshots/jar/jar_closeup.png) | ![](../../docs/screenshots/jar/jar_cracking.png) | ![](../../docs/screenshots/jar/pet_cat.png) | ![](../../docs/screenshots/jar/pet_goldfish.png) | ![](../../docs/screenshots/jar/pet_vacuum.png) |

Preview: `godot --path game res://jar/jar_lab.tscn` (1/2/3 pick a pet, J jar yourself, K smash it, WASD/Space/E drive the pet). Screenshots: `xvfb-run -a godot --rendering-driver opengl3 --path game res://jar/jar_lab.tscn -- --shots=$PWD/docs/screenshots/jar`.
Tests: `game/tests/test_jar.gd` (assertions in `jar_selftest.gd`), scenario `jar_rescue` in `tools/run_tests.sh` (host + client processes, scene `jar_net_lab.tscn`, checker `tests/check_jar_logs.gd`).

## Files
| File | What |
|---|---|
| `jar_system.gd` | `JarSystem` (Node): the whole feature. Signals `jarred(peer_id, pet_id)`, `freed(peer_id, by_peer)`. |
| `jar_station.gd` | `JarStation` (Interactable): plinth, glass, plaque, occupant figure, cracks, shatter, pet bed. Levels place these. |
| `pet.gd` | `Pet` (CharacterBody3D): movement, abilities, states ASLEEP / CONTROLLED / HOMING. |
| `pet_visual.gd` | `PetVisual`: primitive-mesh bodies + procedural animation; `model_path` swaps in a real model. |
| `jar_data.gd`, `pets.json` | Data: pet stats, level -> villain -> pet. |
| `jar_lab*.gd/.tscn`, `jar_net_lab.*` | Preview room, props for the hooks (laser, vase, loot), multiplayer test harness. |

## How it works
1. `JarSystem` (every peer, same node path) scans the `players` group on the host. When a `Player` emits `knocked_out_changed(true)` the host picks the first free jar (level-placed `JarStation`s first, sorted by path so every peer agrees; extra jars are spawned as **fallback stations**), and broadcasts `_apply_jarred(peer, pet_id, station, colour, name)`. Every peer shows the hero in the jar and wakes the pet at the jar's bed.
2. The downed player's own client reads `player.input_source` (the same `InputSource` the Player uses: keyboard, gamepad or bot) and sends `move`, camera `look_yaw`, and jump / interact **press counters** to the host (`unreliable_ordered`, about 30 Hz; counters make a lost packet not lose a jump). The host simulates the pet with that input and streams `pos, yaw, state` back at 15 Hz (`unreliable_ordered`). Clients glide to it. The host's own input is fed directly.
3. Camera: the local downed player gets a `PetCam` (third person behind the pet, mouse look uses `player.look_yaw / look_pitch`, wall-checked). On release the Player's own `CameraRig/Arm/Camera` is made current again. A small HUD label explains the controls; standing heroes near an occupied jar get a "hold E" prompt with a progress bar.
4. Smash: a standing hero holding interact within `interact_range` (2.6 m) of an occupied jar sends hold messages (`unreliable`, every tick; the first tap also arrives via the normal `Interactable` RPC). The host adds `dt / 1.5` while holds are fresh (< 0.3 s old), and removes `1.2 dt / 1.5` when nobody is hitting. At 1.0 the glass shatters (shards, `Sfx`), `freed(peer, smasher, shattered=true)` fires and the host calls `player.revive(smasher)`.
5. Old revive / timeout: `knocked_out_changed(false)` frees the jar with `by_peer = 0`, no shatter (the jar just empties). The pet switches to HOMING (autopilot at 70% speed, jumps if stuck, teleports to the bed after 5 s stuck) and falls asleep (`z z Z`).
6. Late joiners: the host sends a snapshot (jarred players, pets, crack progress) on `Net.player_joined`; a client that attaches late also asks for one. Players that leave are freed silently. Up to 4 jars (one per hero).

Guards never see pets: pets are not in the `players` group (guards read heroes under `Players`), sit on **collision layer 0** (they collide with the world mask 1 only, nothing collides with them, so guards walk through/over them) and expose no `get_guard_flags`.

## Hooks the main thread must add (nothing outside `game/jar/` was edited)
1. **Attach the system in every level** (all peers, after `_build()`; `world/world.gd` or `guard_setup.gd` is the natural place):
   ```gdscript
   var jars := JarSystem.new()          # name is fixed to "JarSystem"
   jars.attach(self)                    # adds it under the level root
   ```
   It must exist on every peer under the same path before players spawn (clients: before `Net.join`, like the guards).
2. **Place jars** (optional): `var j := JarStation.new(); j.position = ...; j.rotation.y = ...; level.add_child(j)` (plaque faces local +Z; the pet bed sits at local (1.7, 0, 1.5)). Place at least one near the Collector's "display room". With none placed the system spawns fallback jars in a row at the centroid of `$SpawnPoints` + (4, 0, 0), snapped to the floor, 4 m apart (`JarSystem.fallback_point` overrides).
3. **Pet selection** is automatic: `Game.level_name` -> `pets.json` `level_villains` -> `villain_pets`. Add each new level to `level_villains` (levels are listed up to level_03 as guesses). `pet_id_override` on the node forces one.
4. **Knockout length.** `Player.KNOCKOUT_TIME` is 10 s, and the guards call `knock_out()` with the default. Being a pet is fun, so the lead may want `knock_out(25.0)` (or raising the constant) so a downed hero gets time to do something; the jar frees them on timeout either way.
5. **Guards hearing the cat**: nothing to add; the cat calls `Game.report_noise(pos, radius)` on the host and `GuardManager` already listens (`Game.noise_emitted` -> `emit_noise`).
6. **Optional prop hooks** (groups, so props need no dependency on `game/jar/`):
   - `Pet.GROUP_KNOCKABLE` (`jar_knockable`): `RigidBody3D` the cat swats off shelves, or any Node3D with `jar_knock(dir: Vector3, pet: Pet)`. A swat that hits makes noise radius 16 m, a miss is a 5 m meow.
   - `Pet.GROUP_SPLASHABLE` (`jar_splashable`): a laser / camera prop with `splash_short_out(pet: Pet) -> void`, called on the **host** for every such node within 2.4 m of the goldfish. The prop decides what "shorted out" means and for how long (the lab laser uses 6 s, see `JarLabProps.LaserProp`). Replicate the result yourself if clients need to see it.
   - `Pet.GROUP_CARRYABLE` (`jar_carryable`): small loot (`Node3D`, `RigidBody3D` is frozen while carried). Optional `jar_carry_started(pet)` / `jar_carry_dropped(pet)`. The item is moved by the host and mirrored by position on clients through a NodePath; if your loot has its own synchroniser, disable it while carried.
7. **UI**: the jar prompt is a plain `Label` on a `CanvasLayer`; restyle with `ui_theme` types if wanted (`JarSystem._ensure_hud`). Set `local_presentation = false` to drive camera and HUD yourself.
8. **Test log events** (when `--test-log`): `jarred`, `freed`, `pet_ability`, `pet_pos` (every 0.5 s per pet).

## Tuning (all in `pets.json` unless noted)
| | Cat | Goldfish | Vacuum |
|---|---|---|---|
| top speed m/s (player walks 6) | 7.5 | 3.0 | 4.8 |
| accel / decel | 40 / 30 | 5 / 4 | 16 / 10 |
| jump | 6.4 m/s, g 18 (about 1.1 m, clears counters) | none | none |
| ability | swat (1.0 s cooldown, 1.5 m, impulse 3.2) | splash (2.0 s, 2.4 m) | grab / drop one item (0.5 s, 1.4 m) |
| noise | hit 16 m, miss 5 m | none | none |
| push force on RigidBodies | 1.6 | 0.8 | 3.0 |
| collider | capsule r 0.22 h 0.62 | sphere r 0.42 | cylinder r 0.36 h 0.2 |
| camera distance / height | 3.2 / 0.9 | 3.6 / 1.1 | 3.0 / 1.0 |

`JarSystem` constants: `SMASH_TIME` 1.5 s, `HOLD_TIMEOUT` 0.3 s, `SMASH_DECAY` 1.2/s, `MAX_JARS` 4, `STATE_HZ` 15, `FALLBACK_SPACING` 4 m. The vacuum ricochets off walls faster than `bump_speed` 2 m/s and wobbles. Cost: 4 pets maximum, each about 30 primitive meshes, no lights, no per-frame allocations beyond the animation.

## Known limits
- Pets are simulated with `CharacterBody3D`, so they do not get shoved by guards or players (by design: layer 0).
- The cat only "jumps on counters" as far as 1.1 m of jump allows; there is no climb assist.
- The jar plays existing sfx stand-ins (`high_five`, `fusion_fail`); real glass shatter, meow, splash and vacuum beeps are in the art list below.
- Late-join is covered by a unit test with a second `JarSystem`, not by a 3-process scenario.

## Art needs (for a GPT task)
Everything has a primitive stand-in; replace via `model_path` (pets, in `pets.json`) or `JarStation.model_path` (jar). Models face **-Z**, origin at the **feet**, 1 unit = 1 m, glTF/GLB or a `.tscn`, low-poly stylized comic look, flat colours or a single texture (same pipeline as the crew), no baked lighting.
1. **Cat "Mr. Biscuit"**, about 0.35 m wide, 0.5 m long body, 0.45 m tall to the ears. Orange tabby, cream belly, white socks, green eyes, pink nose, a perky curved tail (separate bone/node `tail` if possible). Animations: idle, walk/run, jump, swat (right front paw), curled asleep. Rigged is a bonus; the code animates parts by name (`tail`, `head`, `leg0..3`), so unrigged pieces with those names also work.
2. **Goldfish bowl on wheels "Admiral Bubbles"**: round glass bowl (0.85 m) with a happy goldfish, red tray, four rubber wheels with chrome hubs (named `wheel0..3`, spinning on X). Water and fish as separate nodes (`water`, `fish`) so they can slosh. A transparent glass material is fine.
3. **Robot vacuum "Roomba Rex"**: 0.72 m disc, 0.2 m tall, grey shell, white lid, yellow bumper, two big cartoon eyes on the lid, a spinning side brush (`brush`) and a green status LED (`led`).
4. **Display jar**: marble plinth 1.5 x 0.8 x 1.5 m with a brass plaque on the +Z face reading SLIGHT WEAR (a separate quad texture so the text can change), a glass cylinder 1.24 m wide, 2 m tall, with brass collar, dome and knob. The model must keep room for the hero figure (a 1.4 m tall figure stands on the cushion). A second "broken" variant or 3 crack decals; shards are particles.
5. **Pet bed**: round red cushion, 1.3 m, with a pillow.
6. **Audio** (`game/assets/audio`, CC0 pack style): glass shatter, glass tap/crack (looping while smashing), cat meow (small and sad), cat swat + vase crash, splash, vacuum beep (happy and sad) and motor hum, "z z z" snore, pet bed boing.
7. **UI icons** (optional): small cat, fish and vacuum heads for the "you are the pet" banner.
