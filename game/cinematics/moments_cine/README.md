# Signature cinematics (`res://cinematics/moments_cine/`)

Five self-contained cinematic MOMENTS: camera, time scale and staging. They draw no text. Title cards stay with `Moments` (`game/moments`), which can sit on top; each cinematic emits `caption(text)` where a card belongs.

Every scene is a `CineMoment` (`cine_moment.gd`):

```gdscript
const VAN := preload("res://cinematics/moments_cine/van_arrival.tscn")
var c: CineMoment = VAN.instantiate()
add_child(c)
c.caption.connect(func(text): ...)        # optional title-card hook
c.finished.connect(c.queue_free)
c.play({"origin": $Marker})               # no targets = its own small stage
```

- `play(targets := {})`, `skip()`, `prepare(targets)` + `seek(t)` (scrub), signals `finished`, `caption(text)`.
- It makes its own `Camera3D` current and gives the view back to the camera that was current (`restore_camera`, export, default on).
- Space/Enter/Esc skips (`skippable`, or `targets.skippable = false`).
- Exports: `letterbox` (bars, on), `film_grain` (off), `hide_on_finish` (on), `use_engine_time_scale` (on).
- `targets.origin` (Node3D / Transform3D / Vector3) places it in the level and turns its own backdrop, sky and fill lights off, so the level is the set. Add `"stage": true` to keep the stand-alone set (a pocket stage somewhere out of sight).
- The crew in shot are cinematic doubles (the four GLBs, posed by `CineKit.Actor`), not the players. Hide or ignore the real players while it runs.

A cinematic is a function of its clock: `_shot(t)` places everything for time t, and a Tween drives the clock. That is why skip, scrub and frame-exact stills work.

## Hookup, one line each

| Cinematic | Length | Play it on | Line |
|---|---|---|---|
| `van_arrival.tscn` | 7.6 s | level start, `Game.phase == Game.Phase.RIDE_IN` (before the players get control) | `c.play({"origin": lineup_marker, "crew": [2, 0, 1, 3]})`: local -Z of the marker faces the museum, the van stops 3.9 m behind it. Emits `caption("OPENING NIGHT")` at 6.35 s. |
| `vault_reveal.tscn` | 7.0 s | when the vault opens, just before `Game.phase_changed` to `GETAWAY` (the `vault` Moments card can follow it) | `c.play({"prize_node": prize})`: a prize already in the tree is filmed where it stands; one not in the tree is put on the plinth and handed back on finish. For the level's own vault: `{"origin": doorway_floor_marker, "stage": false, "door_node": door, "prize_node": prize}`. |
| `collapse_cine.tscn` | 5.6 s | `Game.phase_changed` to `LOST` with `Game.lost_reason == "collapsed"` (or as a sting when `collapse_time_left` runs low) | `c.play({"origin": floor_marker, "wall_distance": 9.0, "ceiling": 7.0})`. Emits `caption("RUN!")`. |
| `escape_cine.tscn` | 8.0 s clock, about 10.5 s real | `Game.phase_changed` to `WON`, before the results from `Game.run_summary_ready` | `c.play({"origin": van_marker, "door": exit_door})`: local +X is the way out, -Z the building. Emits `caption("TO BE CONTINUED?")` at 6.5 s. |
| `highfive_fusion_cine.tscn` | 3.3 s clock, about 8 s real | `PowerController.fusion_begin`, best kept for the first time a pair discovers a fusion (`FusionBook`) | `c.play({"origin": c.origin_between(pos_a, pos_b), "color_a": ca, "color_b": cb, "crew_a": ia, "crew_b": ib})` (`origin_between` is a static on the scene's script; `crew_*` are crew model indices 0 to 3). It plays `FusionBurstVFX` itself at the release; pass `"burst": false` if gameplay already spawned one. |

All targets are optional, and each script's header lists them.

### Freezing player input
The cinematics touch no player code. While one runs, on each peer that shows it:

```gdscript
player.rooted_left = 99.0                 # player.gd treats rooted_left > 0 as frozen (no move, jump, crouch)
c.finished.connect(func(): player.rooted_left = 0.0)
```

`rooted_left` is local state here. If the host owns it in your build, set it on the host for every player in the shot.

### Slow motion and the network
`Moments` avoids `Engine.time_scale` on purpose so the host simulation never stutters. These cinematics do use it, as asked, through `CineKit.TimeScale`, which restores the old value on finish, on skip, when the node leaves the tree and when it is deleted. `test_cines.tscn` checks all four.

For a beat that plays while the match is live, set `c.use_engine_time_scale = false` before `play()`. The cinematic then slows only its own clock and the simulation keeps real time. The only difference on screen is that the gameplay `FusionBurstVFX` runs at full speed.

| Cinematic | Time scale |
|---|---|
| van_arrival, vault_reveal | 1.0 throughout |
| collapse_cine | dips to 0.4 for a breath before the ceiling drops |
| escape_cine | 1.0, down to 0.3 through the dives, back to 1.0 as the door slams |
| highfive_fusion_cine | 1.0, down to 0.1 at contact for the 180 degree orbit, speed-ramp back to 1.0 |

## CineKit (`cine_kit.gd`)
- Camera maths: `look`, `orbit`, `shake` (deterministic), `whip`, `spring`, `pulse`, `seg`, `smooth`.
- The same moves as Tweens for any `Camera3D`: `dolly`, `orbit_tween`, `shake_tween`, `whip_tween`.
- `TimeScale`: `set_scale(v)` and `release()`, with the guaranteed restore.
- `Letterbox` (CanvasLayer): `amount`, `slide_in()`, `slide_out()`, `set_grain(on)`, `flash`.
- `Actor`: a crew GLB posed by time. `act(clip, t, loop, weight)` samples the clip's tracks, `stance(name, weight)`, `aim(bone, dir)`, `reach_to(point)`, `bend`, `face`. The shipped clips (idle, run, jump, high_five, power_up) are A-pose based, so the hero poses are hand-made stances: relaxed, hips, crossed, fist_up, ready, dive, cheer, reach.
- `Swarm` and `Rain`: closed-form particles in one MultiMesh (dust, rubble, sparkle), no physics and no GPU simulation.
- Dressing: `beam` (additive light shaft, no volumetric fog), `ring` (shockwave), `ground_glow` (fake wet-road reflection), `billboard`, `spot`, `omni`, `environment`.
- `CineVan` (`cine_van.gd`): the navy and gold getaway van (`laundry_van` 1) with a sliding door, beams and cabin light. `CineSets.street()` (`cine_sets.gd`): the stand-alone museum block, night or dawn.

## Budget (docs/GRAPHICS.md)
No volumetric fog, SSAO or SSR is added. With an `origin` the level's own environment is used untouched.

| Cinematic | Lights it adds | Shadow casters among them |
|---|---|---|
| van_arrival | 4 | 0 |
| vault_reveal | 2 | 0 |
| collapse_cine | 4 | 0 |
| escape_cine | 4 | 0 |
| highfive_fusion_cine | 3 | 0 |

The stand-alone stages add their own few lights on top, with at most one shadow caster (the moon or sun, or one spot). Effects are 2 to 5 MultiMesh draws of 40 to 300 quads each.

## Preview, test, re-shoot
```sh
# watch all five in a loop (1-5 jump, Space next, Esc quit)
godot --path game res://cinematics/moments_cine/preview.tscn

# smoke test: play, skip, free mid slow-mo, camera hand-back, time-scale restore (exit 0 = pass)
godot --headless --path game res://cinematics/moments_cine/test_cines.tscn

# re-shoot the stills (4 per cinematic, 1600x900, deterministic, about 1 minute on lavapipe)
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
  --rendering-driver vulkan --audio-driver Dummy --resolution 1600x900 \
  res://cinematics/moments_cine/preview.tscn -- --out=/tmp/cine --quality=medium
#   --only=van_arrival,escape_cine   --times=1.2,3.4 (with --only)   still times live in shoot_cines.gd CINES
```
`--quality=medium` (the `Gfx` override) keeps software Vulkan fast. The High preset's FSR2, SSIL and volumetrics take minutes per frame on lavapipe. `--out` must be an absolute path.

Stills are in `screenshots/` (it has a `.gdignore`, so Godot does not import them).

## Not done yet
- No audio. Good cue points: skid 0.9 s, door 2.2 s, landings from 3.1 s (van_arrival); clunks 0.75 / 1.25 / 1.75 s, door 2.15 s (vault_reveal); crack 1.35 s, drop 2.75 s (collapse_cine); blast 1.75 s, peel-out 3.55 s (escape_cine); contact 0.9 s, release 1.38 s (highfive_fusion_cine).
- Not wired into `Game` or `World`. That is the main thread's call; the lines above are the hookup.
- The doubles do not wear the players' regalia, gauntlets or the Heavy's hair cards (`CrewVisual` needs a `Player`).
- In-level mode (`origin`, no stage) is covered by the smoke test only, not shot inside a real level, so the framing against real walls needs a look.
- Never run on a GPU, so the frame rate is unmeasured.
