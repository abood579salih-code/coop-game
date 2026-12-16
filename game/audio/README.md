# CAPERS audio system

Everything goes through `Sfx` (`core/sfx.gd`), which forwards to the `AudioDirector` in this folder. No autoload, no
`project.godot` change: the director and the buses are created on the first sound. Headless runs stay silent and free.

| File | What it does |
|---|---|
| `audio_events.gd` | **The sound event map.** Every action → files, bus, volume, pitch variation, 3D range, cooldown, voice limit, music duck. Change a sound here, not in game code. Also level ambience beds and auto-emitters. |
| `audio_buses.gd` | The mix: Master (limiter) → Music (tension low-pass), SFX (hall reverb) → Voice, UI, Ambience. Player volumes saved in `user://settings.cfg [audio]`. |
| `audio_director.gd` | Plays events (16 2D + 24 3D voices), ambience, emitters, and **wires itself** to Game, Player and GuardManager signals. |
| `audio_music.gd` | Adaptive music: menu / stealth / chase cross-fades, tension filter, getaway speed-up, ducking. |
| `audio_sliders.gd` | Volume sliders panel for the settings menu. |
| `../tests/test_audio.gd` | QA (files exist and are credited, coverage, mix, limits, music, ambience, wiring). |

## Already working with no other change

- **Adaptive music.** `Game._pick_music()` already calls `Sfx.music()`. Stealth starts softened (8 kHz low-pass) and opens up +2 dB as guards get suspicious. Chase cuts in within 0.5 s, and stealth picks up where it paused once the chase ends. In the getaway with under 20 s left, the chase runs 6% faster. Alarms, stingers and fusions duck the music, which then swells back.
- **Ambience.** Museum room tone + distant night city start when the heist starts (`level_01`, `slice`; other levels get a quieter room tone). They fade out on the menu.
- **3D loops.** Every `LaserGrid` hums and every `VaultPrize` has a vault hum, both added automatically.
- **Guards, in 3D at the guard.** You hear "huh?" / "hey!" voices, radio search chatter, an "all clear" when they give up, a radio click when a chase starts and **guard footsteps** (within 22 m). There's also a 2D "hm?" sting the moment any guard starts investigating.
- **Teammates, in 3D.** Knock-out bonk, revive chime, slide, and mantle grunt, pitched by body size.
- **Collapse countdown.** One tick per second for the last 10 s, higher-pitched for the last 3.
- **Every existing `Sfx.play/step/land/power/loop` call** now goes through the buses, and the guard barks in `guard_setup.gd` are automatically de-duplicated against the new 3D versions.

## One-line hooks for the main thread

Each line is optional and independent. Paste it where described.

| Where | Line |
|---|---|
| `ui/settings_menu.gd` `_ready()`, before the Back button | `box.add_child(AudioSliders.new())` |
| `feel/player_feel.gd` `_step()`: hear teammates' steps from where they are | `Sfx.step(_surface, running, vol + (0.0 if _local else dist * 0.55), pitch, null if _local else player)` |
| `feel/player_feel.gd` `_on_landed()` | same idea: add `, null if _local else player` as the last argument of `Sfx.land(...)` |
| `vfx/power_fx.gd` `play()`, the `_:` branch | `Sfx.power(kind, p)` (3D at the hero) |
| `vfx/power_fx.gd` `play()`, the fusion branches | `Sfx.play_at(&"high_five", a)` / `Sfx.play_at(&"fusion", a)` |
| `player/player.gd` where a jump starts | `Sfx.play_at(&"jump", global_position, 0.0, 1.0, self)` |
| `player/player.gd` `_on_power_pressed()` when the slot is empty or on cooldown | `Sfx.play(&"power_denied")` |
| `powers/power_pedestal.gd` `interact()` (replaces `Sfx.play(&"pickup")` in power_controller) | `Sfx.play_at(&"canister_pickup", global_position)` |
| `powers/heavy_door.gd` when it opens / closes | `Sfx.play_at(&"door_open", global_position)` / `&"door_close"` |
| `powers/laser_grid.gd` `_on_body_entered()` when it trips | `Sfx.play_at(&"laser_zap", body.global_position)` |
| `world/lever.gd` `interact()` | `Sfx.play_at(&"lever", global_position)` |
| `world/vault_prize.gd` `interact()` on grab | `Sfx.play(&"prize_grab")` |
| the vault door, when it opens | `Sfx.play_at(&"vault_open", global_position)` (the keypad already does this; it also drops the stealth music, `AudioDirector.vault_opened()` for any other door) |
| `world/escape_car.gd` when the car starts | `Sfx.play_at(&"car_start", global_position)` then `Sfx.emitter(self, &"car_loop")` |
| `world/escape_zipline.gd` when a rider starts / stops | `Sfx.emitter(rider, &"zipline_loop")` / `Sfx.remove_emitter(rider, &"zipline_loop")` |
| `world/collapse.gd` where a section falls (replaces `Sfx.play(&"collapse")`) | `Sfx.play_at(&"collapse", section.global_position)` |
| `fusions/behaviors/big_door.gd`, `elevator.gd`, `pocket_rocket.gd` on start | `Sfx.play_at(&"fusion_big_door", pos)` (resp. `fusion_elevator`, `fusion_pocket_rocket`) |
| First time a crew discovers a fusion | `Sfx.play(&"fusion_discovered")` |
| HUD: a power comes off cooldown | `Sfx.play(&"power_ready")` |
| `Game.report_noise()` (loud objects, Grow stomps) | `Sfx.play_at(&"thud", pos)` |
| Ping / marker system | `Sfx.play_at(&"ping", pos)` |
| Lobby: join / leave / ready | `Sfx.play(&"ui_join")` / `&"ui_leave"` / `&"ui_ready"` |
| `guard_setup.gd` `_on_bark()` | optional clean-up: only the `guard_alert` line is still needed; the `huh` and `hey` lines are dropped automatically in favour of the 3D versions |

## For level builders

- A 3D loop on any node: `node.set_meta(&"audio_loop", &"amb_hvac")` (air vents), or `&"amb_vault"`, `&"laser_hum"`, `&"car_loop"`.
- New level ambience: add `"level_02": [[&"amb_museum", 0.0], ...]` to `LEVEL_AMBIENCE` in `audio_events.gd`.
- New sound: drop the .ogg in `assets/audio/<folder>/`, add a row to `assets/audio/CREDITS.md` (the test fails otherwise), and add an event in `audio_events.gd`.

## Mix reference (designer defaults; the sliders scale on top)

Music −5 dB, SFX 0, Voice 0 (into SFX), UI −3, Ambience −8. Sliders use a squared curve (50% ≈ −12 dB), and 0% mutes the bus.
The 3D sounds use inverse-distance falloff, about −24 dB at each event's range, and get duller with distance (6 kHz filter).

## Testing

`godot --headless --path game -s res://tests/test_audio.gd` (it is also part of `tools/run_tests.sh`). To hear it, run the
game and play `slice` or `level_01`. Sounds by the CC BY Oculus pack need the credits line, which `ui/credits.gd` shows.

## The Wobble (Big Guy suit)
When the Big Guy suit starts to wobble (`BigGuy.wobbling` flips on, replicated, so every peer) `AudioDirector._wire_big_guy` plays the event `big_guy_wobble` in 3D at the suit (an out-of-tune tuba sting, `stingers/wobble_tuba.ogg`, 3 s, `duck` 4 dB, 4 s cooldown) and calls `AudioMusic.wobble(3.0)`: the playing music sags up to 5% in pitch with a little waving (`AudioMusic.wobble_pitch`, pure) and recovers. The sting is synthesized offline by `tools/audio/wobble_theme.py` (numpy, no samples; needs ffmpeg for the .ogg). Test: `test_audio.gd` ("The Wobble" block).
