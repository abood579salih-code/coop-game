# Level 1 sound

## Adaptive music

Code: `game/audio/audio_music.gd` (state machine), `audio_music_layers.gd` (the four stems), inputs pushed by `audio_director.gd` (`_push_layer_inputs`). Tests: `game/tests/test_audio_music_layers.gd`, `test_audio.gd`.

### Stealth stems (ost_stealth_museum__*, all 17.778 s, 108 bpm)

The four stems start on the same frame, loop together and are never stopped while stealth plays. Only their volume moves. Base is the `stealth` player of `AudioMusic`, so `Sfx.music(&"stealth")` and `AudioMusic.player(&"stealth")` keep working.

| Layer | Plays when | Fade in / out | Trim |
|---|---|---|---|
| base | always in stealth | with the stealth state (2.5 s in, 1.2 s out) | 0 dB |
| near | closest guard to the camera under 14 m, full at 8 m (smoothstep, so it follows distance) | 0.8 s / 1.5 s | -4 dB |
| suspicion | any guard INVESTIGATE or SEARCH, or alarm level 1 | 0.8 s / 1.5 s | -4 dB |
| spotted | a guard is in CHASE and the alarm is not a lockdown. Full for 4 s (the swell), then a 35% bed | 0.8 s / 1.5 s | -3 dB |

The Music-bus low-pass opens from 8 kHz to full with guard tension (was 5 kHz). The 2 dB tension lift on the stealth bus stays.

### State table

| From | Event | To | How |
|---|---|---|---|
| (any) | `Sfx.music(&"stealth")`, first time | stealth | all four stems start at bar one, base only |
| stealth | alarm level 2 (lockdown) | chase | stealth fades out over 1.2 s, chase fades in over 0.5 s and starts on the next beat of the stealth loop (at most 0.56 s later). The Collector sting plays over it |
| stealth, chase | phase GETAWAY (the prize is lifted) | collapse | `ost_collapse` replaces the chase loop for the getaway. See "Vault-door drop, collapse loop and Collector sting" below |
| stealth | alarm level 1 | stealth | suspicion layer only. Alarm 1 no longer starts the chase track |
| chase | `Sfx.music(&"stealth")` after a lockdown | chase, held | waits until no guard is suspicious or chasing (RETURN / PATROL) for 8 s in a row; any alert restarts the timer; a new chase cancels it |
| chase (held) | 8 s calm | stealth | restart: all stems from bar one, base only, the other layers rejoin |
| chase | `Sfx.music(&"stealth")` with no lockdown seen | stealth | immediate |
| stealth, menu, hq | other state and back | same | stems pause together and resume together |
| any | WON or LOST (`Game._pick_music` sends `&""`) | silent | faded out in 0.6 s, then `win` (ost_victory) or `lose` (ost_busted) plays once from `Game.set_phase` |

`Game._pick_music()` asks for chase for `alarm_level >= 2` or phase GETAWAY, stealth otherwise, silence on WON / LOST. `AudioDirector.set_music` answers a chase request during GETAWAY with the collapse state.

### Layer inputs

`AudioMusic.set_layer_inputs(nearest_dist, suspicious, chase, lockdown)` once a frame. `nearest_dist` is metres to the closest guard agent (INF with none). Guard states come from `GuardManager.guard_state_changed` (PATROL 0, INVESTIGATE 1, CHASE 2, SEARCH 3, RETURN 4, STUNNED 5).

### Ending cards (PR 44, `EndingCards.music_cue`)

`AudioDirector.play_cue(id)` stops the heist music and plays the mapped event from `AudioEvents.CUE_EVENTS`: party_waltz (ost_hq), sting_beret (ost_stinger_hero), coin_clink (prize_grab), theme_soft_piano (ost_briefing), city_roar (city_night), sting_encore (ost_stinger_collector), slow_clap (oops_banjo, placeholder), theme_full_band (ost_credits). `silence` plays nothing: The Big Shush credits stay silent on purpose. Connect with `ec.music_cue.connect(func(id: String) -> void: AudioDirector.get_instance().play_cue(id))`.

### Vault-door drop, collapse loop and Collector sting (ladder rungs 5 and 6)

Code: `AudioMusic` (`vault_drop`, `duck_hold`, the `collapse` state), `AudioDirector` (`vault_opened`, `prize_taken`, `_on_alarm_level`). Events `music_collapse` and `sting_collector` in `audio_events.gd`. Test: `test_audio_music_layers.gd`.

| Rung | Trigger | What happens |
|---|---|---|
| Vault door | the `vault_open` sound plays (`CodeKeypad._unlock` plays it on every peer), or `AudioDirector.vault_opened()` | In the stealth state only. The stems fall to -40 dB in 0.4 s while the Music-bus low-pass closes to 600 Hz, hold 5 s, creep back to -6 dB over 2 s, then rise to full over 4 s (11.4 s in all). All four stems keep playing, only the volume moves. A second call during the drop is ignored. |
| Collector sting | `Game.alarm_level_changed` to 2 while phase is CAPER | `ost_stinger_collector` plays once (20 s cooldown) and the music ducks 6 dB, held 4 s, then releases at 6 dB per second. The chase track still starts as before. Not played once the prize is lifted. |
| Collapse | `Game.phase_changed(GETAWAY)` (`VaultPrize.interact` sets it on the grab), or `AudioDirector.prize_taken()` | `AudioDirector.set_music` turns the chase request that `Game._pick_music` sends in GETAWAY into the `collapse` state. Stealth (or chase) fades out, the Music low-pass sits at 800 Hz for 0.5 s of quiet, then `ost_collapse` starts from bar one and fades in over 0.5 s. It runs at 1.0 speed, then 1.03 for the last 10 s of `collapse_time_left`. It cancels a vault drop that is still running. |

No change to `Game.gd` is needed. Hook lines for the main build, only for a different door or a different centerpiece: `AudioDirector.get_instance().vault_opened()` when a vault door opens, `AudioDirector.get_instance().prize_taken()` when the centerpiece is lifted. The sting needs no hook.

Not covered here: the muffle and hit-stop on the lift picture, the vault door bolt sounds, `ost_stinger_collector` under the BUSTED card, `ost_briefing` / `ost_credits` wiring. `ost_chase` between lockdown and the lift is unchanged.

### Previews you can listen to

`python3 tools/audio/render_level01_preview.py` (numpy and ffmpeg only) mixes the real assets offline into `/mnt/project-files/music/level_01/`: one 40 s clip for each of atrium, gallery, vault, street, dock and lobby, a 60 s heist arc (`heist_arc.ogg`: base, near, suspicion, spotted, lockdown handover, victory) and a 40 s `vault_lift.ogg` for the new rungs. Each room clip uses that room's beds, spots, footstep surface, a Schroeder reverb from its reverb params, its Ambience low-pass and the stealth stems at -12 dB. Clips are normalised to about -16 LUFS and kept under -1 dBFS. The folder README says what to listen for. Positions are static (listener at the room centre), so this checks the mix and the ladder, not the 3D feel.


## Rooms, ambience, spots, footsteps, alarm ducking

Data: `game/levels/level_01/audio_rooms.json` (room profiles), `audio_emitters.json` (spot positions), `level_01.json` (room rects). Code: `game/audio/audio_rooms.gd` (`AudioRooms`), `game/audio/level01_spot.gd` (`Level01Spot`). Loops are synthesized by `tools/audio/level01_spots.py` into `game/assets/audio/level01/` (credited in CREDITS.md as CAPERS original, CC0). Test: `godot --headless --path game -s res://tests/test_audio_level01.gd`.

**How it works.** `AudioDirector.set_ambience("level_01")` creates an `AudioRooms` child (and frees it when the ambience stops). Five times a second it finds the local player (the `players` group member with multiplayer authority), looks up the room from the player's x/z against the room rects, with the floor closest to the player's y winning where rooms stack (atrium ground vs mezzanine upper, everything vs the roof). The current room is kept 0.6 m past its edge so doorways do not flicker. On a room change it tweens for 0.8 s (smoothstep): the SFX bus reverb (room size, damping, wet), the Ambience bus low-pass (open outdoors, muffled indoors), the bed gains, and sets the default footstep surface. The first room fades in over 2.5 s with the beds.

**Beds.** The director's museum tone and night city are trimmed per room (`trim_db`). `AudioRooms` owns four more 2D loops on the Ambience bus: HVAC, vault hum, rain, wind. Values in the table are dB offsets from each bed's own event level; beds quieter than -26 dB are left out of the table (-60 is fully off).

| Room | Reverb size / damping / wet | Ambience low-pass | Beds up (dB offset) | Footsteps | Spots |
|---|---|---|---|---|---|
| street | 0.22 / 0.55 / 0.03 | 20000 Hz | city +4, rain +0, wind -14 | concrete | neon buzz, 3 x rain, 2 x drip |
| gallery | 0.42 / 0.75 / 0.10 | 5500 Hz | museum -4, city -22, hvac -6 | wood | 2 x HVAC vent, wall clock, 2 x case / monitor hum |
| dock | 0.72 / 0.30 / 0.26 | 7000 Hz | museum -8, city -12, hvac -2, rain -22 | metal | HVAC vent, 2 x dock machinery, drip |
| atrium | 0.90 / 0.25 / 0.35 | 8000 Hz | museum -2, city -16, hvac -8 | concrete | HVAC vent |
| giftshop | 0.28 / 0.70 / 0.07 | 6500 Hz | museum -4, city -14, hvac -8, rain -24 | soft | neon buzz, freezer hum |
| cells | 0.40 / 0.35 / 0.20 | 6000 Hz | museum -6, city -22, hvac -10 | concrete | drip |
| lobby | 0.48 / 0.65 / 0.11 | 6500 Hz | museum -2, city -14, hvac -6, rain -24 | soft | HVAC vent, wall clock |
| security | 0.18 / 0.75 / 0.05 | 5500 Hz | museum -4, hvac +0 | metal | HVAC vent, wall clock, case / monitor hum |
| anteroom | 0.26 / 0.70 / 0.07 | 6000 Hz | museum -3, hvac -2 | concrete | - |
| mezzanine | 0.85 / 0.30 / 0.30 | 8000 Hz | museum -2, city -16, hvac -6 | concrete | HVAC vent |
| vault | 0.12 / 0.92 / 0.02 | 4500 Hz | museum -16, vault +4 | concrete | - |
| terrace | 0.30 / 0.50 / 0.05 | 18000 Hz | city -2, rain -3, wind -4 | concrete | wind |
| roof | 0.20 / 0.50 / 0.03 | 20000 Hz | city -4, rain -3, wind +0 | concrete | 2 x wind |

Spot emitters are `AudioStreamPlayer3D` loops made by `AudioDirector.emitter()` on the Ambience bus (so the lockdown duck and the Ambience slider apply), with per-spot `max_distance` and `unit_size` from the json (inverse-distance falloff, about -24 dB at the range, duller with distance). The laser hall hum and the vault prize hum already come from the `LaserGrid` / `VaultPrize` auto emitters, so they are not listed.

**Footsteps.** `PlayerFeel.surface_of()` still honours a collider's `surface` meta or `surface_*` group. Only when it finds none does it ask `AudioRooms.default_surface()`: gallery wood, dock metal, security metal catwalk, lobby and gift shop soft carpet, everything else concrete (the atrium marble uses the concrete set). Outside Level 1 the answer is always concrete.

**Alarm ducking.** While `Game.alarm_level >= 2` (lockdown) an `AudioEffectAmplify` on the Ambience bus goes to -6 dB (0.25 s attack) and one on the Music bus to -3 dB, so the siren and guard barks cut through; both return to 0 dB over 1.5 s when the alarm drops. They are separate bus effects, so the volume sliders and the music tension filter (still effect 0 on the Music bus) are untouched. Guard voices and radio are on the Voice bus and are not ducked.

**Tuning.** Change numbers in `audio_rooms.json` (nothing else needs to change); add a spot by adding a row to `audio_emitters.json` with an existing `spot_*` event, or a new event in `audio_events.gd` plus a loop from `level01_spots.py` and a CREDITS row.
