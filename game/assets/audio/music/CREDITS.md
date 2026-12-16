# CAPERS music: credits and sources

All five cues are original compositions written for CAPERS and released as **CC0** (no credit required).
They replace the placeholder `music/stealth_loop.ogg`, `music/chase_loop.ogg`, `stingers/heist_success.ogg`
and `stingers/heist_failed.ogg` from the first audio pack.

| File | Title | Use | Length | Key / tempo | Loops |
|---|---|---|---|---|---|
| `stealth_loop.ogg` | Tiptoe Protocol | sneaking, nobody alerted | 73.85 s (32 bars) | D minor, swing, 104 BPM | yes |
| `chase_loop.ogg` | Leg It! | alarm raised, guards chasing | 45.71 s (32 bars) | E minor, 168 BPM | yes |
| `menu_theme.ogg` | The Crew | main menu and lobby | 34.29 s (16 bars) | G minor, 112 BPM | yes |
| `victory_sting.ogg` | Got Away With It | heist success | 6.95 s | C major | no |
| `fail_sting.ogg` | Busted | heist failed | 7.81 s | D minor | no |

## How they were made

- **Score**: every note is written in `tools/audio/capers_score.py`. Running it rebuilds all five files.
  A plain MIDI copy of each score is in `tools/audio/midi/` for editing in any music program.
- **Instruments**: rendered with FluidSynth using the **FluidR3_GM** soundfont by Frank Wen, MIT license
  (https://member.keymusician.com/Member/FluidR3_GM/index.html, Ubuntu package `fluid-soundfont-gm`).
  The soundfont itself is not shipped in the game, only the rendered audio. No credit is required;
  a courtesy line could read: "Music rendered with the FluidR3_GM soundfont by Frank Wen."
- **Mastering**: loops -16 LUFS, stings -14 LUFS, peaks limited below -1 dBFS, Ogg Vorbis 44.1 kHz stereo.

## Looping in Godot

The three loops are cut on the exact bar line with the reverb tail of the last bar folded under the first
bar, so they repeat without a gap or click. Turn looping on in the Import dock (Loop = on, then Reimport),
or in code: `stream.loop = true` on the `AudioStreamOggVorbis`. All three loop from 0.0 s.
The stealth and chase loops are in related keys, so a 0.5 s cross-fade between them works at any point.

## ost/

| File | Title | Use | Length | Key / tempo | Loops |
|---|---|---|---|---|---|
| `ost/` (16 cues + 12 stealth layers, see `ost/README.md`) | CAPERS OST | title, HQ, briefing, stealth, chase, collapse, victory, busted, credits, stings | 4.8 s to 106.7 s | D minor / D major, 54 to 168 BPM | mixed (loop cues and one-shots) |

- **License**: original compositions, **CC0-1.0** (no credit required).
- **Source**: scores in `tools/audio/ost/` (`cues_a.py`, `cues_b.py`). Rebuild with `python3 tools/audio/ost/cues_a.py` and `python3 tools/audio/ost/cues_b.py` (needs fluidsynth, scipy, ffmpeg).
- **Rendering**: FluidSynth with the **MuseScore General "MS Basic" soundfont** (`MS Basic.sf3`), MIT license. The soundfont is not shipped in the game, only the rendered audio.
