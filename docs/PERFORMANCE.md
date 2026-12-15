# CAPERS performance: 100+ FPS on an RTX 4060 laptop

Target machine: RTX 4060 laptop GPU (8 GB), 32 GB RAM, Windows, 4 players online.
Target: the frame rate never sits below 100 FPS, so both the **average** and the **1% low** must be 100 or more. That is a 10 ms frame budget.

## Run the benchmark (one command)

On the laptop, from the repo folder:

```
tools\run_perf.bat
```

(or double-click `tools/run_perf.bat`; on Linux/macOS `tools/run_perf.sh`).

It needs Godot 4.8. Either have `godot` on PATH, set the `GODOT` variable to the full path of the Godot .exe, or drop the Godot .exe into `tools/`.

It opens a 1920x1080 window, warms up for 3 s, measures for 30 s, prints the result and saves it to `perf-results/latest.txt` (plus `latest.json` and a timestamped copy). Exit code is 0 for PASS and 1 for FAIL.

Before trusting a number: plug the laptop in, use the Windows "Best performance" power mode, and check the `Renderer:` line of the report names the RTX 4060 and not the integrated GPU.

### What it stresses

| Thing | Amount | Why |
|---|---|---|
| Heroes | 4, sprinting and jumping | same mesh, collider and `move_and_slide` as `player/player.tscn` |
| Guards | 60, patrolling, each with a flashlight spot (10 cast shadows) | far more than a real room will hold |
| Props | 400 (300 static exhibits, 100 physics crates) | draw calls and physics load |
| Lights | 1 shadowed sun + 8 shadowed museum spots | shadow cost |
| Power effects | every player fires 4 times a second, plus a Swap and a high-five fusion each time, with 3 auras always on | uses `game/vfx/` when present, otherwise equal-budget stubs |
| Camera | fixed flythrough (low orbit, wide swing, overhead) | identical shots every run |

Heroes and guards are stand-ins so the test needs no network session. Network cost is tiny next to rendering, but the final check is still a real 4-player session.

### Options

Add after the command, for example `tools\run_perf.bat --duration=60 --fullscreen`:

`--duration=30` `--warmup=3` `--frames=N` `--target=100` `--guards=60` `--props=400` `--res=1920x1080` `--fullscreen` `--no-vfx` `--preset=recommended|project` `--out-dir=<folder>`

`--preset=project` runs with whatever `project.godot` says, so you can compare against the recommended settings below.

### Reading the report

- **Average FPS / 1% low FPS**: both must reach the target. 1% low is the FPS over the slowest 1% of frames, which is the stutter people feel.
- **Draw calls**: keep under about 2,000 per frame. The stress scene sits near 1,150.
- **Memory**: RAM and video memory peaks. Budget: under 4 GB video memory so the 8 GB card has headroom.

Headless runs (`HEADLESS=1 tools/run_perf.sh`) draw nothing, so they print `NOT MEASURED`. They only prove the scene builds and runs. On the cloud build machine (no GPU, 2.3 GHz Xeon) the CPU side of the stress scene alone took about 6.9 ms per frame, so game logic and physics fit the 10 ms budget even there; the laptop CPU is far faster.

## Recommended render settings

The benchmark applies these itself with `--preset=recommended`. To make them the game default, put them in `game/project.godot` (Project Settings in the editor):

| Setting | Value | Note |
|---|---|---|
| Renderer | Forward+ | already set. Handles many guard flashlights well |
| `display/window/vsync/vsync_mode` | Disabled for testing | in the shipped game offer V-Sync as an option |
| `application/run/max_fps` | 0 for testing | in game, cap at the screen refresh rate to keep the laptop cool |
| `rendering/anti_aliasing/quality/msaa_3d` | 2x | clean edges on the flat cartoon look. No TAA, no FXAA |
| `rendering/scaling_3d/scale` | 1.0 at 1080p | on a 1440p panel use FSR 2.2 at 0.77 instead of native |
| `rendering/lights_and_shadows/directional_shadow/size` | 2048 | default 4096 is wasted on this art style |
| `rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality` | Soft Low | |
| `rendering/lights_and_shadows/positional_shadow/atlas_size` | 2048 | |
| `rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality` | Soft Low | |
| Sun shadow | 2 splits, max distance 60 m | set on the DirectionalLight3D |
| Environment | Glow on. SSAO, SSIL, SDFGI, SSR, volumetric fog off | the expensive screen-space passes buy little for a toon look |
| `rendering/occlusion_culling/use_occlusion_culling` | On, with baked occluders per level | museum rooms hide most of the level behind walls |
| `physics/common/physics_interpolation` | On | physics ticks at 60; without this, movement looks like 60 FPS even at 144 |

## Rules for content, so it stays above 100

- Shadow-casting lights in view: at most about 12. Guard flashlights do not cast shadows unless the guard is close to a player.
- Repeated props (crates, pedestals, confetti) should use MultiMesh or share one mesh and one material so they batch.
- Characters: at most about 15k triangles for heroes, 8k for guards, one material each. Imported meshes get automatic LODs.
- Power effects: follow the budget in `game/vfx/README.md` (unshaded billboards, no lights, under ~400 live particles in the worst moment).
- Hero crew models (game/assets/models/crew, GPT's rigged Meshy set): showoff, heavy, menace, professional, 38k triangles each (about 152k for a full 4-player lobby, under the 2 M scene budget), 19 bones, 5 clips, one 2K embedded texture each (extracted to WebP at import, VRAM-compressed by Godot when exported), Godot-generated mesh LODs (`meshes/generate_lods=true`) and shadow meshes. One shared mesh resource per model; instances own only a skeleton and animator. Gauntlets, regalia and hair are small unshadowed extras. Over the 15k per-hero guideline on purpose. Animation is switched off for off-screen players. The rim overlay (PlayerReadability) adds one draw call per hero mesh surface and the local player has one shadowless fill light.
- Re-run `tools\run_perf.bat` after adding a level, a character model or an effect. If it drops below 100, the report's draw calls and memory lines say where to look first.

## Render counters per viewpoint (rendering stream, software Vulkan, 1600x900)
Measured with `tools/shots.sh level_01 /tmp/out 1600x900 --perf-log --quality=high|low` (add `slice` for the slice). The numbers are `Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_PRIMITIVES_IN_FRAME` and `RENDER_TOTAL_OBJECTS_IN_FRAME` for the frame just drawn, shadow passes included, so they are GPU-independent and comparable with the budget in `docs/GRAPHICS.md` (draw calls under 1,500). They include the environment art's props. Frame time is not measured here (no real GPU); run `tools\run_perf.bat` on the laptop.

Level 01, with the environment art as of this measurement:

| Viewpoint | High draws | High prims | High objects | Low draws | Low prims | Low objects |
|---|---|---|---|---|---|---|
| player_view | 734 | 218,784 | 877 | 556 | 169,128 | 695 |
| street_front | 720 | 187,798 | 834 | 507 | 127,002 | 608 |
| street_level | 854 | 241,530 | 1030 | 678 | 173,928 | 822 |
| atrium | 1293 | 301,658 | 1507 | 913 | 211,074 | 1086 |
| gallery | 576 | 98,452 | 703 | 328 | 56,402 | 425 |
| vault | 647 | 75,504 | 719 | 563 | 52,542 | 628 |
| lobby | 1252 | 277,178 | 1431 | 902 | 189,510 | 1044 |
| laser_hall | 1094 | 245,370 | 1229 | 540 | 154,950 | 641 |
| street_walk | 841 | 239,920 | 1038 | 747 | 207,598 | 931 |
| street_hero | 1074 | 252,140 | 1254 | 870 | 188,026 | 1022 |

- Lighting, sky and post cost in draw calls is the High minus Low difference: 120 to 380 in the worst rooms (moon cascades and the 8 shadow slots re-draw visible casters), well under the 600 allowance. The remainder is scene content, which is what grows when props are added: the atrium and lobby are the heaviest views at about 1,250 draw calls on High.
- Slice at High (before the latest props): street overview 431, lair front 824; Low 324 and 692; Ultra 494 and 1,007 (4 cascades, 12 shadow slots, SDFGI).
- If a view nears 1,500: lower `dir_splits` or `shadow_lights` in `game/render/graphics_settings.gd`, add `visibility_range` to small props, or merge static props into MultiMeshes.
