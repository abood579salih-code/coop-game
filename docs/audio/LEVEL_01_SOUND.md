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
| stealth | alarm level 2 (lockdown) or phase GETAWAY | chase | stealth fades out over 1.2 s, chase fades in over 0.5 s and starts on the next beat of the stealth loop (at most 0.56 s later). Under 20 s on the collapse the chase runs at 1.06 |
| stealth | alarm level 1 | stealth | suspicion layer only. Alarm 1 no longer starts the chase track |
| chase | `Sfx.music(&"stealth")` after a lockdown | chase, held | waits until no guard is suspicious or chasing (RETURN / PATROL) for 8 s in a row; any alert restarts the timer; a new chase cancels it |
| chase (held) | 8 s calm | stealth | restart: all stems from bar one, base only, the other layers rejoin |
| chase | `Sfx.music(&"stealth")` with no lockdown seen | stealth | immediate |
| stealth, menu, hq | other state and back | same | stems pause together and resume together |
| any | WON or LOST (`Game._pick_music` sends `&""`) | silent | faded out in 0.6 s, then `win` (ost_victory) or `lose` (ost_busted) plays once from `Game.set_phase` |

`Game._pick_music()` chooses chase for `alarm_level >= 2` or phase GETAWAY, stealth otherwise, silence on WON / LOST.

### Layer inputs

`AudioMusic.set_layer_inputs(nearest_dist, suspicious, chase, lockdown)` once a frame. `nearest_dist` is metres to the closest guard agent (INF with none). Guard states come from `GuardManager.guard_state_changed` (PATROL 0, INVESTIGATE 1, CHASE 2, SEARCH 3, RETURN 4, STUNNED 5).

### Ending cards (PR 44, `EndingCards.music_cue`)

`AudioDirector.play_cue(id)` stops the heist music and plays the mapped event from `AudioEvents.CUE_EVENTS`: party_waltz (ost_hq), sting_beret (ost_stinger_hero), coin_clink (prize_grab), theme_soft_piano (ost_briefing), city_roar (city_night), sting_encore (ost_stinger_collector), slow_clap (oops_banjo, placeholder), theme_full_band (ost_credits). `silence` plays nothing: The Big Shush credits stay silent on purpose. Connect with `ec.music_cue.connect(func(id: String) -> void: AudioDirector.get_instance().play_cue(id))`.

### Not done

Vault-door music drop, `ost_collapse` and the Collector sting at lockdown (LEVEL_01_MOMENTS rungs 5 to 6) are not wired.
