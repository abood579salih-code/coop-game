# CAPERS look pass and mood presets

One full-screen post pass (`LookPass`) plus per-level mood data. It complements `render/` (LightingRig, ScreenFinish, alarm grade); it replaces nothing.

Files: `look_pass.gd/.gdshader`, `look_presets.gd`, `level_moods.gd`, `light_mood_rig.gd` (the `LightMoodRig` class), `preview_look.tscn` + `shoot_look.gd`, `shoot.sh`.

## What the pass does (single canvas_item shader, layer -2)
Sobel ink-edge darkening on luma (thin, multiplies colour down by at most `ink_strength`, never draws black lines), luma-normalised split-toning (cool shadows, warm highlights), soft vignette, edge chromatic aberration, light animated grain, contrast/saturation trims, plus moment uniforms `flash` (alarm), `slowmo`, `kick` (impact). `intensity` blends the whole thing. Under `DisplayServer` "headless" every call no-ops.

Layer -2 draws before `ScreenFinish` (layer -1) and the HUD, so it grades the clean 3D image. ScreenFinish also does vignette/grain/aberration; when LookPass is on, either lower Gfx "finish" or leave both (the look presets are tuned light enough to stack).

## Hookup (main thread)
```gdscript
# once per level, after LevelLighting.apply(world, name):
var look := LookPass.attach(self, LevelMoods.for_level(level_id))       # level_id e.g. "level_02"
LookPresets.apply_environment(rig.env, LevelMoods.for_level(level_id), 1.0)   # optional env nudge, does not stack
# L2 / L3 set dressing (self-contained, <=1 shadowed light each besides the main rig):
if level_id == "level_02": LightMoodRig.build(world, &"clockwork_amber", Vector3(x, floor_y, z), Vector3(24, 8, 24))
if level_id == "level_03": LightMoodRig.build(world, &"abyss_green", Vector3(x, floor_y, z), Vector3(24, 8, 24))
# pulses:
Game.alarm_level_changed.connect(func(l: int) -> void: if l > 0: look.pulse(&"alarm"))
Game.phase_changed.connect(func(p: Game.Phase) -> void:
    if p == Game.Phase.GETAWAY: look.set_preset(&"getaway_red", 1.5)
    elif p == Game.Phase.CAPER: look.set_preset(LevelMoods.for_level(level_id), 1.5))
# moments: look.pulse(&"slowmo", 1.2)  look.pulse(&"impact")  look.set_enabled(false)  (Gfx low tier)
```
`LightMoodRig.set_shadows(false)` turns off its shadowed lights on low Gfx tiers. `queue_free()` on the rig removes everything it added.

## Perf
One draw of a full-screen quad: 3 taps for aberration + 8 for Sobel (ink only runs when `ink_strength > 0`), about 11 texture reads and ~60 ALU per pixel. Estimate on an RTX 4060 laptop at 1080p: 0.15 to 0.3 ms (bandwidth bound, taps are cache-local); 1440p about 0.4 ms. Not measured on real hardware (the sandbox is lavapipe). Cheaper tier: set `ink_strength` to 0 via `set_param("ink_strength", 0.0)` (drops to 3 taps). `LightMoodRig`: 1 shadowed spot + 2 to 3 unshadowed omnis, ~130 particles total.

## Presets
| name | level | shadows | highlights | notes |
|---|---|---|---|---|
| neutral | any | near-neutral cool grey | warm white | 15% tone, light ink |
| street_night | level_00 / slice | cool blue (0.42,0.56,1.0) | sodium orange (1.0,0.76,0.46) | blue-orange, vignette 0.22 |
| museum_gold | level_01 The Collector | plum-brown | rich gold (1.0,0.82,0.42) | saturation 1.10 |
| clockwork_amber | level_02 Madame Minute | teal-blue (0.18,0.52,0.70) | brass amber (1.0,0.68,0.26) | pendulum shadows, dust motes |
| abyss_green | level_03 Leviathan | deep teal-green | acid lime (0.72,1.0,0.38) | heavy vignette 0.34, aberration 0.0016, caustics |
| getaway_red | getaway phase | magenta-plum | hot orange | stronger vignette/ink |

`LookPresets.environment_tweaks(name)` returns exposure multiplier, tonemap white, saturation/contrast multipliers, glow intensity multiplier and bloom, fog colour + mix, all as data.

## Re-shoot
```
look/shoot.sh                 # all presets, about 2 min on lavapipe, writes look/screenshots/{look,compare}_<preset>.png
look/shoot.sh --only=abyss_green
```
Underlying command: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver vulkan --resolution 1600x900 res://look/preview_look.tscn -- --out=/tmp/look` (`--vfog` enables volumetric fog in the stage; off by default because it is very slow on software Vulkan). compare_*.png: left without the pass, right with it, same crop.

## Notes
Tuned on a small stand-in stage with the real crew models and PropFactory props, not inside the real levels; expect to adjust `ink_threshold` / `split_tone` once seen under LightingRig. Ink may speckle on busy texture normals; raise `ink_threshold` first.
