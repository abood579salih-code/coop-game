# CAPERS OST: hook-up guide

Sixteen full cues and twelve stealth layers, all in this folder. Every file is an original composition released as **CC0** (see `../CREDITS.md`, section `ost/`).
All files are Ogg Vorbis, 44.1 kHz stereo, mastered to -16 LUFS for loops and -14 LUFS for stings.
Loudness below is the integrated LUFS measured in `tools/audio/ost/report_a.json` and `report_b.json`.

## Full cues

| File | Title | Use | Type | Seconds | BPM, key | LUFS |
|---|---|---|---|---|---|---|
| `ost_title.ogg` | Capers Main Title | title screen and main menu | loop | 106.667 | 108, Dm | -16.0 |
| `ost_hq.ogg` | The Daily Caper | hideout / HQ hub | loop | 40.000 | 96, Dm | -16.1 |
| `ost_briefing.ogg` | Briefing Room | mission briefing | loop | 19.200 | 100, Dm | -16.0 |
| `ost_stealth_museum.ogg` | Museum After Hours | stealth, Collector museum level | loop | 17.778 | 108, D minor | -16.1 |
| `ost_stealth_clock.ogg` | Tick Tock Lair | stealth, Madame Minute clock lair | loop | 19.394 | 99, D minor | -16.0 |
| `ost_stealth_kaiju.ogg` | Something Big Is Breathing | stealth, Leviathan level | loop | 32.000 | 60, D minor | -16.0 |
| `ost_chase.ogg` | Caught Red-Handed (chase) | guards chasing, alarm raised | loop | 24.615 | 156, D minor | -16.0 |
| `ost_kaiju_escape.ogg` | Run From The Leviathan | kaiju chase | loop | 12.800 | 150, D minor | -15.9 |
| `ost_collapse.ogg` | Everything Is Falling (collapse) | collapse and escape countdown | loop | 11.429 | 168, D major, rising | -16.0 |
| `ost_credits.ogg` | Capers Credits Medley | credits | loop | 85.714 | 112, D | -16.1 |
| `ost_victory.ogg` | Case Closed | heist success | one-shot | 26.962 | 126, D | -14.1 |
| `ost_busted.ogg` | Busted | caught, heist failed | one-shot | 6.500 | 80, Dm | -13.9 |
| `ost_stinger_hero.ogg` | Hero Sting | hero reveal | one-shot | 6.194 | 136, D | -14.0 |
| `ost_stinger_collector.ogg` | Collector Sting | collector reveal | one-shot | 6.000 | 96, Dm | -14.0 |
| `ost_stinger_leviathan.ogg` | Leviathan Sting | boss (Leviathan) reveal | one-shot | 6.756 | 54, Dm | -14.0 |
| `ost_stinger_minute.ogg` | Minute Sting | timer villain (Madame Minute) | one-shot | 4.836 | 132, Dm | -14.0 |

Loop cues are meant to repeat seamlessly. One-shot cues (victory, busted, stings) play once and stop.
In Godot, set `stream.loop = true` on loop cues and leave it `false` on one-shots.

## Stealth layers

Each stealth level ships as a full mix (`<cue>.ogg`) plus four stems (`<cue>__<layer>.ogg`).
The stems of one cue have identical length (checked with ffprobe) and are sample-aligned loops.
Start all four at the same frame and let them loop together. Do not also play the full mix on top of them.
Fade each stem in and out by guard alert state, not by a single mixed track.

| Cue | Layer file | Layer | LUFS |
|---|---|---|---|
| museum | `ost_stealth_museum__base.ogg` | base | -26.9 |
| museum | `ost_stealth_museum__near.ogg` | near | -20.5 |
| museum | `ost_stealth_museum__suspicion.ogg` | suspicion | -20.5 |
| museum | `ost_stealth_museum__spotted.ogg` | spotted | -21.3 |
| clock | `ost_stealth_clock__base.ogg` | base | -26.8 |
| clock | `ost_stealth_clock__near.ogg` | near | -21.3 |
| clock | `ost_stealth_clock__suspicion.ogg` | suspicion | -20.4 |
| clock | `ost_stealth_clock__spotted.ogg` | spotted | -21.8 |
| kaiju | `ost_stealth_kaiju__base.ogg` | base | -18.0 |
| kaiju | `ost_stealth_kaiju__near.ogg` | near | -17.6 |
| kaiju | `ost_stealth_kaiju__suspicion.ogg` | suspicion | -26.6 |
| kaiju | `ost_stealth_kaiju__spotted.ogg` | spotted | -21.7 |

The stems are not level-matched to each other. In the museum and clock cues the base stem sits about 5 to 6 dB under the near and suspicion stems, and in the kaiju cue the base is the loudest stem. Set a per-layer target gain rather than assuming equal volume.

### Suggested mapping (guard alert state to layer)

| Game state | Layers playing |
|---|---|
| sneaking, nobody alerted | base |
| a guard is within hearing range | base + near |
| any guard is alerted (suspicious) | base + suspicion (near stays on if in hearing) |
| chase begins | spotted, then crossfade to `ost_chase.ogg` over 0.5 s |

The fade time for the stems is not in the spec. 0.5 s is a suggested default.

## Hooking it up

The event mapping in `game/audio/audio_events.gd` is on the PR #2 / #25 branch and is **not** on this branch. That file maps the events `music_menu`, `music_stealth` and `music_chase`, and in its current form it only plays `menu_theme.ogg`, `stealth_loop.ogg` and `chase_loop.ogg`.
On this branch the same mapping sits in `game/core/sfx.gd` (lines 19 to 22). The file was not changed here.

For each level, the integrator changes three lines in the event map (example for the museum level):

```
&"music_menu": "music/ost/ost_title.ogg",
&"music_stealth": "music/ost/ost_stealth_museum.ogg",
&"music_chase": "music/ost/ost_chase.ogg",
```

Use `ost_stealth_clock.ogg` or `ost_stealth_kaiju.ogg` for the other stealth levels. For the kaiju level, map `music_chase` to `ost_kaiju_escape.ogg`. Any new loop event must also be listed in the loop array (`LOOPS` in `sfx.gd`) or it will not repeat.

The stem layers need their own event names (for example `music_stealth_near`), each mapped to a stem file. The same event-map pattern applies, but the stems must be played and faded by the game logic, not just swapped.

## Rebuilding

The music is generated from code in `tools/audio/ost/`.

```
python3 tools/audio/ost/cues_a.py   # title, HQ, briefing, credits, victory, busted, stings
python3 tools/audio/ost/cues_b.py   # museum, clock, kaiju, chase, collapse, kaiju escape
```

Requirements: `fluidsynth`, `scipy`, and `ffmpeg`. The soundfont is MS Basic.sf3 (MIT) and downloads to `/opt/sf` on first run (URL in `tools/audio/ost/engine.py`).
The measurements that populate `report_a.json` and `report_b.json` come from the same run.

## Credits

Original compositions, CC0-1.0. The theme was composed with Fable and arranged with the scripts in `tools/audio/ost/`. The rendered audio uses the MS Basic soundfont (MIT). Only the rendered audio ships with the game.
