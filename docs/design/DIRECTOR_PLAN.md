# CAPERS director plan

Written 2026-12-16 after the owner's playtest: "graphics not immersive", "HUD, captions and prompts look like slop", "movement feels cheap", "I held Shift and nothing worked".

This plan sits on top of `docs/UX_DIRECTION.md`, `docs/ART_DIRECTION_V2.md` and `docs/design/VISION.md`. It does not repeat them. It says where the build still falls short of them, what to do next, in what order, and who does it.

How to read it: section 0 is the whole plan on one page. Sections 1 to 4 are instructions for the people building. Section 5 explains every technical word. All millisecond costs are estimates until measured on the RTX 4060 laptop. Godot property names were written from Godot 4.x knowledge; check each against the 4.8 class reference before use.

Who is who: **Claude** = the code thread. **GPT** = the asset maker (Codex) and second reviewer. **Owner** = you.

---

## 0. One-page summary: the 10 moves, in order

| # | Move | Why it is first | Who | Effort |
|---|------|-----------------|-----|--------|
| 1 | Make sprint answer. Fix the sprint lesson so it needs real sprinting, and give sprint a payoff you can see and hear within 0.1 s. | This is the exact moment you got lost. Found in code: the "HOLD TO SPRINT" chip ticks itself done when Shift is held while standing still, and the step passes on position alone. | Claude | S |
| 2 | One type scale, one prompt, one caption style. Delete everything else. | Four files use four text sizes (18, 26, 34, 44). Captions are 18 px although the UX doc says 32. That mismatch is the "slop". | Claude | M |
| 3 | Pull the camera in and add sprint effects (4.5 m to 3.2 m, speed lines, faster FOV kick). | Cheapest change to "movement feel" and it makes the hero and the world look better at once. | Claude | S |
| 4 | Real animation set and an AnimationTree: walk, jog, sprint, crouch, start, stop, land. | Movement feels cheap mostly because three clips are stretched to cover every speed, so feet slide. Physics numbers are already fine. | GPT clips, Claude tree | L |
| 5 | Bounce light and reflections: VoxelGI baked at level load, box reflection probes per room, remove the blue fog. | The world looks flat because nothing bounces light and nothing reflects. Biggest picture gain per millisecond. | Claude | M |
| 6 | Light shafts and a light hierarchy in three hero rooms. | One strong, warm, visible beam per room is what reads as "immersive" in a museum at night. | Claude | S to M |
| 7 | Bevelled edges, correct brick size, CC0 PBR textures at a fixed texel density. | Fixes "blocky" at the source. Sharp 90 degree edges and 45 cm bricks give away placeholder geometry. | Claude (ArchKit), GPT (texture sets) | M |
| 8 | Hero assets and a prop kit: statue, portico, 12 small props, 8 grime and wet-floor decals. | Rooms need things in them at human scale. Empty rooms never look real. | GPT | L |
| 9 | Occlusion culling and a hard frame-time gate (8.5 ms GPU at High) checked on every build. | Protects 100 FPS while items 5 to 8 add cost. | Claude | M |
| 10 | Three owner decisions (below) and a 10 minute playtest after each build using `PLAYTEST_FEEDBACK_FORM.md`. | Keeps direction tied to what you feel, not to what the docs claim. | Owner | S |

Owner decisions needed (each is a pick from options, no technical knowledge needed):
1. **Camera distance.** Claude builds a toggle for 2.8, 3.2 and 3.8 m. You pick by feel.
2. **How comic versus how real.** Three screenshots of the same room with ink outlines at off, thin, bold. You pick.
3. **Sprint lesson strictness.** Must the player truly sprint to pass (recommended), or can they walk through and be reminded later?

GPT second opinions are listed in section 6. Use them for the five decisions that are expensive to reverse.

---

## 1. Player fantasy and the first five minutes

### 1.1 Fantasy

**"We are a team of lovable amateurs with real superpowers pulling off a heist that keeps going wrong in funny ways, and we get away with it together."**

Pillars (each is a test a feature must pass):
1. **Powerful body.** Moving, jumping and sprinting feel good with nothing else on screen. Test: is a lap around an empty car park fun for 30 seconds?
2. **Better together.** The best moments need two players (fusion, boosts, rescues). Test: does each level force one "I need you here" moment in the first three minutes?
3. **A place you believe.** The museum looks like somewhere with a cleaner, a budget and a history. Test: can you tell what a room is for without reading a label?

Where the build falls short: pillar 1 fails at the sprint lesson, pillar 3 fails on lighting and scale. Pillar 2 is taught last (step 7 of 8), which is too late to be the hook; see 1.4.

### 1.2 What actually went wrong with Shift

Verified in `game/levels/level_00/tutorial_director.gd`:
- `_drive_hint` treats `sprint` as a held hint. `Input.is_action_pressed("sprint")` alone finishes it. Holding Shift while standing still shows a "done" tick and the hint disappears. The player did the thing asked and nothing moved.
- `_check("sprint")` passes when the player is beyond the boom gate or past `CARPARK_Z`. Sprint input and speed are never checked. A player can pass the sprint lesson without ever sprinting, then be asked to sprint later with no idea how.
- The payoff is weak even when sprint works: jog to sprint takes 0.30 s (`sprint_accel 10`), the FOV kick eases in over 0.35 s (`cam_fov_in`), the camera sits 4.5 m back so the speed change is small on screen, and there is no sprint clip, so the legs look the same.

### 1.3 Sprint payoff specification (move 1)

All of these fire from `PlayerFeel.sprint_intensity` which already exists.

| Layer | Target | Now |
|-------|--------|-----|
| First response | Sound and camera start within 100 ms of Shift plus a move key | FOV ease starts but takes 0.35 s to finish |
| Speed ramp | 5 to 8 m/s in 0.19 s: `sprint_accel` 10 to 16 | 0.30 s |
| FOV | +10 degrees, in 0.18 s, out 0.40 s (`cam_sprint_fov` 10, `cam_fov_in` 0.18, `cam_fov_out` 0.40) | +8, in 0.35, out 0.5 |
| Camera arm | +0.35 m while sprinting, same easing as FOV | `_arm_extra` exists; confirm value |
| Speed lines | Comic streaks at the screen edges, 6 to 10 lines, opacity = intensity x 0.5, none in the centre 60% of the screen | missing |
| Footsteps | Cadence follows speed (about 2.6 steps/s jogging, about 4.1 sprinting with the 1.95 m stride), plus a heavier sample set for sprint | cadence exists, single sample set |
| Start sound | One short "whoosh plus shoe scuff" on sprint start, quiet breath loop after 3 s | missing |
| Body | Sprint clip with 6 degree forward lean (lean exists in code, clip missing) | run clip sped up |
| Dust | Keep existing `DustFx.puff` | exists |
| Gamepad | 80 ms light rumble on sprint start | missing |
| Shift with no move key | Hero drops into a ready stance and a short "rev" sound plays; the prompt changes to two key caps: `W` + `SHIFT` | nothing happens |

No stamina bar. Sprint is unlimited. A sprint meter would be one more HUD element teaching the player to stop doing the fun thing.

Settings: add "Sprint: hold / toggle" (accessibility, and the fastest fix for players who find holding Shift awkward).

### 1.4 First five minutes, minute by minute

Works on the existing 8 steps (`walk, jump, sprint, badge, sneak, sample_vent, fusion, mug_getaway`). Rule for every step: **one sentence from Brenda, one gold waypoint, one key prompt. The prompt completes only when the action has had its effect, shows a tick for 0.6 s, then leaves.**

| Time | Step | What the player sees and does | Completes when | Code change |
|------|------|-------------------------------|----------------|-------------|
| 0:00 to 0:14 | Cold open | 3 comic panels, 4.5 s each, hold any key to skip. Also plays as one 5 s panel when "Skip to the heist" is chosen, so nobody starts with no context. | Panels end or skip | Play short version on skip path |
| 0:14 to 0:40 | 1 walk | Spawn facing a lit path with a gold marker 8 m ahead. Prompt: four key caps `W A S D` and a mouse icon "LOOK". | 5 m moved (as now) and the mouse moved more than 30 degrees total | Add look check |
| 0:40 to 1:10 | 2 jump | Barrier across the path. `SPACE` cap appears only within the existing near-barrier distance. | Past the barrier (as now) | none |
| 1:10 to 2:00 | 3 sprint | A 24 m straight to the boom gate. The gate starts lowering when the player crosses a painted line and takes 4.0 s. Jogging takes 4.8 s and fails. Sprinting takes about 3.2 s and passes. Prompt: `W` + `SHIFT` caps with "SPRINT". | Passed the gate **and** sprint intensity was above 0.8 for at least 1.0 s in this step | Replace position-only check; hint finishes on intensity above 0.8 for 0.6 s, not on key state |
| | sprint, fail case | Gate closes with a soft bonk, Brenda has one dry line, player is placed back at the line after 2 s. Second fail: prompt grows 25% and pulses. Third fail: gate time becomes 6 s so nobody is stuck. | | Fail counter |
| 2:00 to 2:30 | 4 badge | Door reader glows gold. World-anchored `E` cap with a ring that fills while held. | Flag set (as now) | none |
| 2:30 to 3:20 | 5 sneak | Trevor the guard with a visible vision cone. `CTRL` cap. Being seen costs nothing here: Trevor sighs, player resets 5 m back. | In the lab (as now) | Confirm no fail state can strand the player |
| 3:20 to 3:50 | 6 sample_vent | One interact, a short payoff animation. | Flag set | none |
| 3:50 to 4:30 | 7 fusion | The hook. Two heroes (or hero plus bot when solo) combine. Camera pulls back 1.5 m for 1 s, big comic card, music sting. This is the screenshot moment. | Flag set | Make sure solo players get a bot partner without waiting |
| 4:30 to 5:00 | 8 mug_getaway | Timed run to the exit using sprint and jump together. Ends on a Scrapbook stamp. | Phase WON | none |

Timing rules:
- Nudge (waypoint pulse and prompt re-show): 12 s for steps 1 to 3, 25 s after. Now 25 s everywhere, which is too slow for the first minute.
- Buddy help at 45 s stays.
- Brenda's line for a step must contain the verb the player needs. Jokes go in the second sentence, never in place of the instruction. UX_DIRECTION D3 already flagged the line that tells players not to sprint.
- First launch: the highlighted menu button is "Start" and it goes to Orientation Day. Level lists are for returning players.
- Log per step: time to complete, fails, nudges shown. `Log.event("tutorial_step", ...)` exists; add `duration` and `fails`. A step taking more than 60 s for a new player is a design bug.

---

## 2. Rendering: what buys the most picture per millisecond

### 2.1 Budget

100 FPS = 10 ms per frame. Target **8.5 ms GPU** and **5 ms CPU** at High so a busy 4 player scene still holds 100. Laptop 4060 has 8 GB video memory and its power limit varies by model, so treat the lower end as real.

Estimates at 1080p output on a laptop RTX 4060, Forward+. Measure with the Godot Visual Profiler (Debugger, Visual Profiler) and replace these numbers.

| Feature | Est. cost (ms) | Visual gain | Verdict for High |
|---------|----------------|-------------|------------------|
| Opaque geometry and depth prepass (1.1M tris, 700 draws) | 2.0 to 3.0 | base | required |
| Shadows: 8 shadowed spot/omni, 4096 atlas | 1.0 to 2.0 | high | keep, see 2.4 |
| **VoxelGI** (half-res GI on) | 0.8 to 1.5 | very high | **add** |
| SDFGI | 2.0 to 3.5 | high, but noisy indoors | keep off (Ultra only) |
| LightmapGI (baked) | about 0.1 | highest | not possible today, see 2.2 |
| ReflectionProbe, `UPDATE_ONCE`, 1 to 2 per room | about 0.1 | high | **add** |
| SSAO (medium, half size) | 0.5 to 0.8 | medium | keep |
| SSIL (half size) | 0.8 to 1.2 | low once VoxelGI is on | **turn off at High** |
| SSR | 0.6 to 1.0 | medium on wet or polished floors only | keep at 32 steps, or drop if over budget |
| Volumetric fog (64 x 64 x 64) | 0.5 to 1.0 | very high with shafts | keep, retune |
| Glow | 0.2 to 0.4 | medium | keep, retune |
| Tonemap, adjustments, LUT | under 0.1 | high | keep, add LUT |
| Decals (about 40 visible) | 0.1 to 0.3 | high | **add** |
| FSR2 upscale | 1.0 to 1.5 | saves more than it costs only at low scale | re-test, see 2.5 |
| TAA alone | 0.3 to 0.5 | stable edges | alternative to FSR2 |
| MSAA 2x | 0.8 to 1.5 | crisp edges | no |
| Depth of field | 0.4 to 0.8 | low in play | cutscenes and photo mode only |
| Existing `screen_finish` shader, rim overlay | 0.2 to 0.4 | style | keep, measure |
| Transparents, particles, rain | 0.3 to 0.8 | medium | keep |
| HUD | 0.1 to 0.2 | | keep |

Expected High total after changes: about 7.5 to 9.5 ms. If measured above 8.5, cut in this order: SSR, then volumetric fog volume to 48, then FSR2 scale to 0.67.

### 2.2 Global illumination: the one real choice

Level geometry is built at load from data (`level_01.tscn` is a 278 byte stub; `level_01.gd` builds from `level_01.json`). That decides it:

- **LightmapGI** gives the best look for a static museum at almost zero frame cost, but it bakes only in the editor and needs a second UV set on every mesh. It cannot bake geometry that exists only at runtime. It becomes possible only if levels are exported once to saved scenes. That is a pipeline change, not a setting. Put it to the GPT review (section 6, Q1).
- **VoxelGI** can be baked from script with `VoxelGI.bake()` (documented as usable in exported projects; confirm on 4.8). **Recommended now.**
- **SDFGI** needs no bake but costs the most, leaks light through thin walls and shimmers in small rooms. Keep Ultra only.

VoxelGI setup:
- One `VoxelGI` node per level wing, `size` covering the wing with 1 m margin, `subdiv = VoxelGI.SUBDIV_128` (256 only for the hero hall). Keep volumes under about 40 m on the long side so a voxel is about 0.3 m.
- All static meshes: `gi_mode = GeometryInstance3D.GI_MODE_STATIC`. Lights that should bounce: `light_bake_mode = Light3D.BAKE_STATIC` or `BAKE_DYNAMIC`.
- `VoxelGIData`: `interior = true` for rooms with no sky, `use_two_bounces = true`, `propagation = 0.5`, `energy = 1.0` to start, `bias = 1.5`, `normal_bias = 1.0`. Raise both bias values if light leaks.
- Project: `rendering/global_illumination/gi/use_half_resolution = true`, `rendering/global_illumination/voxel_gi/quality = Low` (High on Ultra).
- Bake during the loading screen after geometry is built. Expect seconds, not minutes. Cache `VoxelGIData` to `user://` keyed by a hash of the level JSON so the second load is instant.
- Wall thickness matters. VoxelGI leaks through walls thinner than about one voxel. ART_DIRECTION_V2 already asks for thick walls; this makes it a rendering requirement (at least 0.3 m).
- When VoxelGI is on, lower `ambient_light_energy` so rooms are not lit twice. Dark corners are what make the lit areas look good.

### 2.3 Do first (in this order, each shippable alone)

1. **Remove the blue fog indoors.** Interior zones: `fog_enabled = false`, or `fog_density` at or below 0.0005 with a neutral warm-grey `fog_light_color`. Blue depth fog over an interior is the flattening ART_DIRECTION_V2 describes. Use volumetric fog for air instead.
2. **Reflection probes.** One `ReflectionProbe` per room: `update_mode = UPDATE_ONCE`, `box_projection = true`, `interior = true`, `size` = room size, `max_distance` = room diagonal, `enable_shadows = false`, `ambient_mode = AMBIENT_DISABLED` once VoxelGI is on. A probe helper already exists at `game/render/lighting_rig.gd:199`; check that it is called for every room in levels 00 and 01, since the scan found no probes in use. Project: `rendering/reflections/reflection_atlas/reflection_size = 256`, `reflection_count = 64`.
3. **VoxelGI** as in 2.2, then turn SSIL off at High.
4. **Light hierarchy per room**: one key (warm, shadowed, strongest), one fill (cool, no shadow, a quarter of the key energy), one or two accents on the exhibit (shadowed spot, narrow). Three shadowed lights per room at most. Every other light has `shadow_enabled = false`. Give every light `distance_fade_enabled = true`.
5. **Light shafts** in three hero rooms (2.6).
6. **Grade**: keep AgX, add contrast and a LUT (2.7).
7. **Decals and textures** (2.8, 2.9).

### 2.4 Screen-space effects: exact values for High

`Environment` properties:

| Property | Value | Note |
|----------|-------|------|
| `ssao_enabled` | true | |
| `ssao_radius` | 1.0 | metres; larger reads as dirt |
| `ssao_intensity` | 2.0 | |
| `ssao_power` | 1.5 | |
| `ssao_detail` | 0.5 | |
| `ssao_horizon` | 0.06 | |
| `ssao_sharpness` | 0.98 | |
| `ssao_light_affect` | 0.15 | a little AO in direct light helps the comic look |
| `ssil_enabled` | false at High, true at Ultra | VoxelGI covers it |
| `ssr_enabled` | true | only pays off with glossy floors |
| `ssr_max_steps` | 32 | |
| `ssr_fade_in` / `ssr_fade_out` | 0.15 / 2.0 | |
| `ssr_depth_tolerance` | 0.2 | |
| `glow_enabled` | true | |
| `glow_intensity` | 0.5 | now 0.7, which hazes the frame |
| `glow_strength` | 1.0 | |
| `glow_bloom` | 0.0 | only bright things should glow |
| `glow_hdr_threshold` | 1.0 | |
| `glow_hdr_scale` | 2.0 | |
| `glow_blend_mode` | `GLOW_BLEND_MODE_SCREEN` | |
| `glow_levels/3`, `/4`, `/5` | 1.0, 0.6, 0.3 (others 0) | tight halo, not a wash |

Project settings: `rendering/environment/ssao/quality = Medium`, `rendering/environment/ssao/half_size = true`, `rendering/environment/screen_space_reflection/roughness_quality = Low`, `rendering/environment/glow/upscale_mode = Bicubic`.

Emissive rule: screens, signs, lasers and alarm lights use `emission_energy_multiplier` between 2 and 6 so they cross the glow threshold. Nothing else does.

Shadows: `rendering/lights_and_shadows/positional_shadow/atlas_size = 4096` (keep), `positional_shadow/soft_shadow_filter_quality = Low`, per light `shadow_blur = 1.0`, `shadow_bias = 0.05`, `shadow_normal_bias = 1.0`. Any directional light used indoors (moonlight through skylights): `directional_shadow_mode = SHADOW_PARALLEL_2_SPLITS`, `directional_shadow_max_distance = 60`.

### 2.5 Anti-aliasing and upscaling

- In Godot, FSR2 does its own temporal anti-aliasing. Having TAA on as well is redundant; confirm what the High preset really does and set `rendering/anti_aliasing/quality/use_taa = false` when `rendering/scaling_3d/mode` is FSR 2.2.
- FSR2 at 0.77 of 1080p renders about 1478 x 832 and is visibly soft, with ghosting on thin comic outlines. Run an A/B on the laptop: (A) FSR2 at 0.77, (B) native 1080p with TAA and `fsr_sharpness` unused, (C) FSR2 at 1.0 as pure anti-aliasing. Pick the sharpest that holds 8.5 ms. My expectation is that B wins at 1080p and FSR2 earns its place only at 1440p and above. This is section 6, Q4.
- `rendering/anti_aliasing/quality/use_debanding = true` (stops stripes in fog and dark gradients).
- No MSAA. It costs more than TAA here and does nothing for shader or specular shimmer.
- Set `rendering/textures/default_filters/anisotropic_filtering_level = 8x` and use anisotropic filtering on floor and wall materials. Floors seen at a low angle from a third-person camera are blurry without it. Cost is close to nothing.

### 2.6 Volumetric fog and light shafts

- `volumetric_fog_enabled = true`, `volumetric_fog_density = 0.012` in hero rooms and 0.004 elsewhere (now 0.004 everywhere, too thin to show a beam), `volumetric_fog_albedo` warm grey (0.9, 0.88, 0.82), `volumetric_fog_anisotropy = 0.6` (beams brighten when you look toward the light), `volumetric_fog_length = 48`, `volumetric_fog_gi_inject = 0.5`, `volumetric_fog_ambient_inject = 0.0`, `volumetric_fog_temporal_reprojection_enabled = true`, `..._amount = 0.9`.
- Project: `rendering/environment/volumetric_fog/volume_size = 64`, `volume_depth = 64`, `use_filter = true`.
- Per light: `light_volumetric_fog_energy = 0` on every light except the shaft lights, which get 2 to 4. This is the control that matters. One or two shaft lights per hero room, shadowed, shining through a window, skylight or doorway so the beam has an edge.
- Use `FogVolume` nodes (box, with a negative-density `FogMaterial`) to clear fog from small rooms and corridors so only halls are hazy.
- Hero rooms for the first pass in level 01: entrance hall, main gallery with the statue, vault approach.

### 2.7 Tonemap and grade

- Keep `tonemap_mode = Environment.TONE_MAPPER_AGX`. AgX holds bright colours well but looks a little flat and pale by default, which works against a comic look.
- `adjustment_enabled = true`, `adjustment_contrast = 1.08`, `adjustment_saturation = 1.12`, `adjustment_brightness = 1.0`.
- `adjustment_color_correction`: a 3D LUT texture per zone. `game/render/color_grade.gd` exists; confirm it feeds this property and author three LUTs: Museum Night (teal shadows, amber highlights), Alarm (push red, lift contrast), Escape or Dawn. A LUT is free at runtime and is the fastest way to a "directed" look.
- Fixed exposure per zone is right for a stealth game. Do not add auto exposure; it would brighten the shadows players hide in.
- Vignette: subtle, in the existing `screen_finish.gdshader`, about 12% darkening at the corners. Stronger only while crouched in shadow, as stealth feedback.
- Depth of field: off in play. Use `CameraAttributesPractical` with `dof_blur_far_enabled = true`, `dof_blur_far_distance = 12`, `dof_blur_far_transition = 8`, `dof_blur_amount = 0.06` only in the cold open, the fusion moment and Scrapbook photos.

### 2.8 Materials and textures

- Sources: ambientCG and Poly Haven, both CC0. Record each asset's ID in a `CREDITS` list even though CC0 needs no credit.
- Sizes: 2K for walls and floors, 1K for props, 512 for small props. Import with VRAM compression. Pack occlusion, roughness and metallic into one ORM texture (`ORMMaterial3D` or `orm_texture`).
- **Texel density: 512 px per metre** on anything the camera gets within 3 m of. One 2K wall texture covers 4 m x 4 m, then tiles.
- **Real sizes.** A brick is 21.5 cm long with a 1 cm joint. Now 40 to 50 cm, which makes the hero look child sized. Fix by setting UVs in metres in ArchKit, not by scaling per material.
- Triplanar (`uv1_triplanar = true`, `uv1_world_triplanar = true`, `uv1_triplanar_sharpness = 4`) only as a stopgap for meshes without proper UVs. It samples every texture three times. Metre-based UVs from ArchKit are cheaper and look better.
- Always use normal maps (`normal_enabled`, `normal_scale = 1.0`) and roughness maps. Roughness variation is what stops a wall looking like plastic. Marble floor 0.15 to 0.3, painted wall 0.6 to 0.8, brick 0.85.
- **Bevels.** No real edge is perfectly sharp, and a sharp edge catches no highlight. Add a 1 to 2 cm chamfer with smoothed normals on every ArchKit edge the player sees (door frames, plinths, steps, sills, columns). It costs a few triangles per edge and is the largest single fix for "blocky". Normal-map bevels are an alternative for GPT-made props.
- Break tiling: a second, larger-scale detail or grime texture multiplied over walls (`detail_enabled`, `detail_blend_mode = BLEND_MODE_MUL`, `detail_uv_layer` at one fifth scale), plus decals.

### 2.9 Decals

`Decal` nodes with `texture_albedo`, `texture_normal`, `texture_orm`:
- Wet patches and polish streaks on floors: ORM decal with roughness about 0.05 and `albedo_mix = 0.0`, so it only makes the floor shinier. With SSR and probes this is the cheapest "wow" in an interior.
- Grime in corners and along skirting, drip stains under vents, scuffs at doors, cable shadows, floor arrows and room signage.
- Rules: `upper_fade` and `lower_fade` 0.3, `normal_fade = 0.3` so decals do not smear onto perpendicular faces, `distance_fade_enabled = true` with `distance_fade_begin = 25`, `distance_fade_length = 5`. Cap around 40 visible, 150 per level. `rendering/textures/decals/filter = Anisotropic 4x`.
- GPT delivers a first atlas of 8: 2 wet, 2 grime, 2 scuff, 1 drip, 1 crack.

### 2.10 Keeping it fast

- Occlusion culling: `rendering/occlusion_culling/use_occlusion_culling = true`. Create `OccluderInstance3D` with `BoxOccluder3D` for each wall and floor slab from the level JSON at build time. In a museum of closed rooms this removes most of the level from each frame.
- `visibility_range_end` of 30 to 40 m with a fade on small props and decals.
- `MultiMeshInstance3D` for repeated trims, balusters, bricks and lights fittings.
- `mesh_lod_threshold` left at default for automatic LODs. GPT assets ship with at least a 50% and a 25% LOD (statue 60k, 30k, 15k).
- Gate: the build script records average and 1% low frame time on a fixed camera path in level 01 at High. Fail the build over 8.5 ms average or 12 ms 1% low.

---

## 3. HUD, captions and prompts

UX_DIRECTION already sets pillars, grid, palette and panel style, and they are right. The problem is that the code does not follow them: four files hard-code four sizes, captions are 18 px grey with an outline (the doc says 32 px on a solid panel), and tutorial, cold open and briefing each look like a different game. The fix is enforcement, then removal.

### 3.1 One type scale, in one file

All sizes for the 1920 x 1080 canvas. Put them in one place (`game/ui/hud/comic.gd` is the natural home) and forbid numeric font sizes anywhere else. Add a test that greps `game/ui` and `game/levels` for `add_theme_font_size_override` with a literal number and fails the build.

| Token | Size | Font | Used for | Replaces |
|-------|------|------|----------|----------|
| `T_TITLE` | 64 | Bangers | Cold open panel text, moment cards, level name | cold open 34, briefing 44 |
| `T_HEAD` | 40 | Bangers | Briefing headers, results | briefing 44 |
| `T_CAPTION` | 32 | Nunito SemiBold | Spoken captions, briefing body | captions 18, tutorial 26 |
| `T_OBJECTIVE` | 28 | Barlow Condensed Bold, caps | Objective line | mixed |
| `T_PROMPT` | 26 | Barlow Condensed Bold, caps | Key cap glyphs and the word beside them | mixed |
| `T_LABEL` | 22 | Barlow Condensed SemiBold, caps | Speaker names, crew names, distances | mixed |
| `T_MIN` | 20 | | Nothing on screen is smaller, ever | 18 |

Cream `#fff4d6` text on navy `#0f1a3a`, or ink `#0a0f24` on cream. Grey `#8d96b5` only for disabled items, never for anything the player must read. No outlined text floating over the world: text sits on a panel. A user scale slider (90% to 130%) multiplies every token.

### 3.2 Safe areas and zones

Keep UX_DIRECTION's margins: 64 px sides, 48 px top and bottom. Zones, each with one owner:

- Top left: objective (one line, plus one optional sub-line).
- Top centre: alarm meter. Hidden at zero.
- Top right: watch timer. Hidden when no timer is running.
- Bottom left: crew strip. Hidden when everyone is healthy and nothing has changed for 5 s.
- Bottom centre, lower band (baseline 96 px above the bottom safe edge): captions.
- Bottom centre, upper band (centred around y = 760): the single key prompt when it is not attached to a world object.
- Centre: only the reticle or interaction dot, and moment cards for at most 1.5 s.
- Screen centre 50% stays clear during play.

### 3.3 Captions

- Box: navy panel at 92% opacity or more, 4 px ink border, no rounded corners, 24 px horizontal and 14 px vertical padding. Maximum width 1000 px, centred.
- At most 2 lines and about 42 characters per line. Longer speech is split into consecutive captions at sentence or clause breaks, never mid-phrase.
- Speaker: name in `T_LABEL` caps in that speaker's colour, on its own tab above the top-left of the box. The spoken text is always cream. Brenda gold `#f5b800`. Each hero keeps their crew colour. Guards red `#e63946`. Colour is never the only signal: the name is always written.
- Duration: `seconds = clamp(1.0 + characters / 17.0, 1.8, 6.0)`. That is about 17 characters per second, a common subtitle reading rate. Leave a 0.15 s gap between captions. If the voice line is longer than the formula, the caption stays until the audio ends.
- In: 120 ms fade plus 8 px rise. Out: 100 ms fade. No typewriter effect for spoken lines; it makes reading slower.
- One caption at a time. A higher-priority line (objective-critical) replaces a lower one (flavour); flavour lines are dropped, not queued, if they are more than 2 s late.
- Settings: caption size (S 26, M 32, L 40), background on or off, speaker names on or off. Captions default on.

### 3.4 Prompts and key caps

- **One prompt at a time.** Priority: danger response (revive, escape), then the interactable under the reticle, then the tutorial hint. Lower ones wait.
- **Put the prompt on the thing.** Interact prompts are anchored in the world at the object (door reader, vent, loot) and scale between 0.8 and 1.0 with distance. Only prompts with no object (move, sprint, jump) sit in the bottom-centre band.
- Key cap: cream fill, 3 px ink border, 6 px corner radius (the one allowed rounded shape, because it is a picture of a key), 4 px darker lip along the bottom so it reads as a physical key. Minimum 48 x 48 px, glyph in `T_PROMPT` ink. Wide keys (`SHIFT`, `SPACE`, `CTRL`) are 2.2 times as wide with the word written out. Mouse buttons use a mouse picture with the button filled gold. Gamepad glyphs swap in within one frame of the last input device changing.
- Next to the cap: one or two words, a verb first. "SPRINT", "BADGE IN", "HOP". Never a sentence.
- Hold actions: a gold ring or bar fills around the cap for the hold time. Releasing early drains it in 150 ms.
- Combination: caps side by side with a plus sign (`W` + `SHIFT`).
- Confirmation: on success the cap presses down 3 px, flashes gold for 120 ms, shows a tick for 0.6 s, then fades over 300 ms. It confirms on the **effect**, not on the key press.
- Teaching prompts show the first three times an action is needed, then never again unless the player stalls for 12 s. Interact prompts always show.

### 3.5 What hides and when

Because UX_DIRECTION bans text below 92% opacity, elements are either fully there or gone. No half-faded clutter.

| Element | Shown | Hidden |
|---------|-------|--------|
| Objective line | 5 s after any change, and while the objective key is held (suggest Tab) | otherwise collapses to a small gold marker icon only |
| Waypoint | always while an objective exists, at most one gold marker plus distance in `T_LABEL` | within 3 m of the target |
| Alarm meter | above zero, and 3 s after returning to zero | at zero |
| Crew strip | on damage, down, power use, and for 5 s after | all healthy and idle |
| Watch timer | while a timer runs. Red and pulsing under 20 s | no timer |
| Key prompt | per 3.4 | |
| Power tiles | on cooldown, on ready (punch animation), in the first level | idle and ready after level 01, optional setting to keep |

### 3.6 Remove

- Any text under 20 px, any grey body text, any outlined text over the world.
- Step counters ("3/8") and any raw state name or debug text in the play view.
- The word-only "HOLD TO SPRINT" chip. Replace with key caps per 3.4.
- Controls lists on screen during play. `controls_diagram.gd` belongs in the pause menu only.
- Duplicate information: the objective text must not also appear on the waypoint.
- More than one pulsing or bobbing element at a time. Motion means "look here"; two of them means neither.
- Per-file panel styles. One caption box, one card, one key cap, all from `comic.gd`.

### 3.7 How shipped games handle it (general patterns, not specifics)

- **Deep Rock Galactic**: very little is on screen all the time; objective detail and the map are pulled up by the player when wanted, and teammates point at things in the world rather than reading UI.
- **It Takes Two**: almost no persistent HUD. Prompts appear at the object, in the world, at the moment they matter, and every new mechanic is taught by a small safe space built for only that mechanic.
- **Hades**: one strong, consistent visual language for every panel, with named speakers and portraits, so dialogue never looks like a debug overlay.
- **Marvel's Spider-Man**: contextual button prompts sit in one predictable spot, the screen corners stay light, and subtitle size and background are player options.

The shared lesson: consistency and restraint read as "professional" far more than decoration does.

---

## 4. Movement feel

### 4.1 Diagnosis

The physics numbers are now in a good range (they were fixed after UX_DIRECTION D6). The cheap feel that remains comes from four things, in order:
1. **Animation.** Three clips (idle, run, jump), one `AnimationPlayer`, play rate clamped 0.7 to 1.4. Crouch at 2.5 m/s needs a rate of 0.45 from a clip authored at 5.5 m/s, sprint at 8.0 needs 1.45. Both hit the clamp, so the feet slide. There is no start, stop, land or sprint motion.
2. **Camera too far.** 4.5 m makes the hero small, hides the body language and exposes the boxy rooms.
3. **Sprint has little payoff** (section 1.3).
4. **Sound is thin.** One footstep set, nothing for starts, stops or cloth.

### 4.2 Numbers: current versus target

| Value | Now | Target | Change |
|-------|-----|--------|--------|
| Jog speed | 5.0 m/s | 5.0 | keep |
| Sprint speed | 8.0 m/s | 8.0 | keep |
| Crouch speed | 2.5 m/s | 2.5 | keep |
| Ground accel | 26 m/s2 (0 to jog in 0.19 s, about 12 frames at 60) | 8 to 12 frames | keep |
| Ground decel | 28 m/s2 (stop from jog in 0.18 s, slides 0.45 m) | same | keep |
| Sprint accel | 10 m/s2 (0.30 s) | 16 (0.19 s) | **change** |
| Stop from sprint | 0.29 s, about 1.1 m | same, plus a skid clip above 7 m/s | add clip |
| Turn rate | 10 rad/s | 10; at sprint, a reversal over 135 degrees drops speed to 60% for 0.15 s with a plant-and-pivot | add pivot |
| Air accel | 35 m/s2 (`movement_tuning.gd`), higher than ground | 14 to 18 | **check and lower**: steering better in the air than on the ground feels floaty |
| Jump velocity / gravity | 9 / 26: apex 1.56 m, 0.35 s up | keep | keep |
| Fall multiplier | 1.4 | 1.4 to 1.6 | keep |
| Jump cut | not confirmed | releasing jump while rising multiplies upward speed by 0.5 | add if missing |
| Apex hang | none | gravity x 0.7 while vertical speed is under 1.5 m/s | add |
| Coyote / jump buffer | 0.12 / 0.12 s | 0.10 to 0.15 | keep |
| Interact buffer | none known | 0.15 s | add |
| Anim crossfade | 0.2 s for everything | idle to move 0.12, move to idle 0.15, into jump 0.05, into land 0.08 | **change** |
| Camera arm | 4.5 m | 3.2 default, 2.6 crouched, +0.35 sprinting | **change**, owner picks |
| Shoulder offset | 0.7 m | 0.55 | change with arm |
| FOV | 70, +8 sprint | 70, +10 sprint, in 0.18 s, out 0.40 s | **change** |
| Follow lag | h 12, v 8 | keep; add 0.4 m look-ahead in the move direction, eased over 0.5 s | add |
| Yaw lag | none | none. Never lag the player's own look input | keep |
| Head bob | 0.012 walk, 0.032 sprint | at most a third of that; see 4.6 | **reduce** |

### 4.3 Animation set (GPT delivers, in place, looping where marked)

All locomotion clips are **in place** (the character animates on the spot and code moves the body). Every loop starts on the same pose: left foot contact at frame 0, right foot contact at 50%. Each clip states the speed it was authored for.

| Clip | Loop | Authored speed | Cycle length | Notes |
|------|------|----------------|--------------|-------|
| idle | yes | 0 | 3 to 4 s | breathing, weight shift |
| walk | yes | 1.8 m/s | 1.00 s | gamepad half-stick, carrying |
| jog | yes | 5.0 m/s | 0.72 s | the existing run clip is 0.708 s at 5.5; re-author or relabel |
| sprint | yes | 8.0 m/s | 0.56 s | forward lean, bigger arm swing |
| crouch_idle | yes | 0 | 3 s | |
| crouch_walk | yes | 2.5 m/s | 0.90 s | |
| start_jog | no | | 0.20 s | push-off from idle |
| stop_jog | no | | 0.25 s | weight settles |
| stop_sprint | no | | 0.35 s | skid |
| pivot_180 | no | | 0.30 s | sprint reversal |
| jump_start | no | | 0.10 s | plays after takeoff, not before |
| fall | yes | | 0.8 s | |
| land_soft, land_hard | no | | 0.15 s, 0.35 s | chosen by fall speed |
| carry_upper | yes | | | upper body only, layered |

Possible sources for a base set, both to be licence-checked before use: CC0 animation libraries (for example Quaternius), or Mixamo retargeted to the crew rig. Custom clips from GPT for anything character-specific.

### 4.4 AnimationTree design (Claude builds)

Replace the direct `AnimationPlayer` control in `crew_visual.gd` with an `AnimationTree`:

```
AnimationNodeStateMachine (root)
  Locomotion  (AnimationNodeBlendTree)
     stand   = BlendSpace1D by speed: idle 0, walk 1.8, jog 5.0, sprint 8.0   (sync on)
     crouch  = BlendSpace1D by speed: crouch_idle 0, crouch_walk 2.5          (sync on)
     Blend2(stand, crouch) by crouch amount, eased 0.15 s
     TimeScale = actual speed / authored speed at the blend point, clamped 0.85 to 1.15
     Add2 lean (existing lean and pitch values, additive)
     Blend2 with bone filter (spine and up) for carry_upper
  JumpStart -> Fall -> Land      (xfade 0.05 / 0.08)
  Stop, Pivot                    (short one-shots that return to Locomotion)
  Mantle, Fusion, Knockout       (bespoke, see 4.5)
```

**Stride matching** is what kills foot slide: the blend space picks the clips either side of the current speed, sync keeps their foot timing aligned, and the time scale makes up the small remainder. With clips at 0, 1.8, 5.0 and 8.0 the correction never needs to exceed about 15%, so feet stay planted. Acceptance test: in a side view at 2.5, 5.0 and 8.0 m/s, a planted foot drifts less than 3 cm.

Footsteps: once the tree exists, fire footstep sounds and dust from method tracks at the foot-contact frames of each clip instead of from distance travelled, so sound and picture can never drift.

Network: remote players drive the same tree from replicated speed, crouch and airborne flags. No animation state is sent.

### 4.5 Root motion versus in place

- **In place for all locomotion.** The body is moved by code, so input responds on the next physics tick, and the networked position stays authoritative.
- **Root motion only for short scripted moves** where the feet must match the world exactly: mantle, vault over the barrier, fusion, get-up from knockout. Play them with the start pose warped to the target (ledge height, partner position) and lock input for the clip length, never more than 0.6 s.
- Do not use root motion for starts, stops or turns. It looks lovely and feels like wading through treacle in a co-op action game.

### 4.6 Jump, land, camera, shake

- **Jump has no wind-up delay.** Velocity is applied on the press. Anticipation is faked: the mesh squashes to 92% height for 2 frames after takeoff, then stretches to 105% on the way up.
- **Landing tiers by fall speed**: under 6 m/s a 80 ms squash with no speed loss; 6 to 12 m/s `land_soft`, speed x 0.85, small camera dip (the damped spring already exists); above 12 m/s (`HARD_LANDING`) `land_hard`, 0.3 s of reduced control, shake, dust ring, heavy thump. Holding a direction on a hard landing turns it into a roll that keeps 70% speed.
- **Camera collision**: `SpringArm3D` margin 0.2 m. Pull in instantly when blocked, ease back out at about 6 m/s so it does not pop.
- **Screen shake** uses a trauma value from 0 to 1 that decays at 1.5 per second; shake strength is trauma squared. Rotation only, at most 0.6 degrees, with no positional shake over 3 cm. Events: hard landing 0.4, explosion nearby 0.6, alarm trigger 0.25. `FeelSettings.shake_scale` already lets players turn it down; keep that and add an off switch.
- **Head bob**: in a third-person game the bounce belongs to the character, not the camera. Cut camera bob to about a third of the current values and remove any roll while sprinting. If the camera feels dead afterward, add 1 to 2 cm of vertical follow from the hip bone instead.
- **Hit stop**: 50 ms freeze on takedowns and fusion impact. Local only.

### 4.7 Sound (short list, large effect)

- Footsteps: at least 5 samples per surface per gait (walk, jog, sprint), random pitch within 6% and volume within 2 dB, never the same sample twice running. Surface detection exists (`surface_of`).
- One-shots: start scuff, stop scuff, sprint whoosh, jump effort, landing thump scaled by fall speed, cloth rustle on turns.
- Loops: wind tied to speed above 6 m/s, breath after 3 s of sprint.
- Every interact has three sounds: press, progress, success or fail. A failed press makes a sound too ("every press answers").

### 4.8 Input

- Sprint works whichever order Shift and the move key are pressed. Add hold or toggle.
- Jump buffer 0.12 s (exists), interact buffer 0.15 s, crouch is a toggle on keyboard by default with a hold option.
- Gamepad: radial dead zone 0.15, walk below 55% stick, jog above; sprint on stick click (toggle) by default.
- Acceptance test for "every press answers within 100 ms": record at 120 fps and count frames from key down to first visible or audible change, for move, jump, sprint, crouch and interact.

---

## 5. Glossary (plain language)

| Term | Meaning |
|------|---------|
| FPS / frame time | Pictures drawn per second. 100 FPS means each picture has 10 thousandths of a second (ms) to be made. |
| GPU / CPU | The graphics chip draws the picture; the main processor runs the game rules. |
| Forward+ | Godot's most capable drawing mode for PCs. |
| Draw call | One instruction to draw one object. Too many slow the game. |
| Tris (triangles) | The small flat pieces every 3D model is made of. |
| LOD | A simpler copy of a model swapped in when it is far away. |
| Global illumination (GI) | Light bouncing off surfaces onto others, so a red wall tints the floor. |
| SDFGI | A live GI method. No preparation needed, costly, can leak indoors. |
| VoxelGI | A GI method that first records the room as a grid of small cubes. Cheaper and steadier than SDFGI. |
| LightmapGI / baked lighting | Lighting worked out in advance and painted onto surfaces. Best looking and almost free, but cannot change. |
| Bake | Doing a slow calculation once ahead of time and saving the result. |
| UV / UV2 | The map that says which part of an image goes where on a model. UV2 is a second map used for baked light. |
| Reflection probe | A snapshot of a room used to fake reflections on shiny things. |
| Box projection | A correction that makes a probe's reflections line up with the room's walls. |
| SSR | Reflections made from what is already on screen. Good on wet floors, cannot show things off screen. |
| SSAO | Soft shadow added in corners and creases. |
| SSIL | A screen-only version of bounced light. |
| Volumetric fog / light shafts | Fog that light can be seen passing through, giving visible beams. |
| Anisotropy (fog) | How much beams brighten when you look toward the light. |
| Glow / bloom | A soft halo around very bright things. |
| Emissive | A surface that gives off its own light, like a screen. |
| Tonemap (AgX, Filmic) | The rule that turns the scene's real brightness range into what a monitor can show. AgX is a modern, film-like one. |
| Exposure | Overall brightness, like a camera setting. |
| Colour grading / LUT | A colour recipe applied to the final picture to set mood. A LUT is the recipe saved as a small file. |
| Vignette | Slight darkening at the screen corners. |
| Depth of field | Blurring things far from the point of focus, like a camera lens. |
| Anti-aliasing | Smoothing jagged edges. |
| TAA | Anti-aliasing that blends several frames. Smooth, slightly soft. |
| MSAA | Anti-aliasing that samples edges several times. Sharp, costly. |
| FSR2 / upscaling | Drawing a smaller picture and enlarging it smartly to save time. |
| Render scale | How much smaller that picture is (0.77 means 77% in each direction). |
| Ghosting | Faint trails behind moving things, a side effect of TAA or FSR2. |
| Debanding | Removing visible stripes in smooth gradients. |
| Anisotropic filtering | Keeps floor textures sharp when seen at a low angle. |
| PBR | Materials described by real properties (colour, roughness, metal) so they react correctly to any light. |
| Normal map | An image that fakes small bumps and grooves without extra triangles. |
| Roughness | How matte or glossy a surface is. |
| ORM | One image holding three material maps (occlusion, roughness, metal) to save memory. |
| Triplanar | Projecting a texture from three sides so it needs no UV map. Easy but costs more. |
| Texel density | How many texture pixels cover one metre of surface. Keeping it even stops some things looking blurry next to others. |
| Bevel / chamfer | A small slanted cut on an edge so it catches light like a real one. |
| Decal | A sticker projected onto surfaces: stains, puddles, signs. |
| CC0 | A licence meaning free to use for anything, no credit required. |
| Occlusion culling | Not drawing what is hidden behind walls. |
| MultiMesh | Drawing many copies of one object in a single instruction. |
| Shadow atlas | One big image that holds all the lamps' shadow information. |
| VRAM | The graphics chip's memory. |
| Visual Profiler | Godot's tool that shows how long each part of a frame takes. |
| HUD | Information drawn over the game view. |
| Diegetic | Information shown by something inside the world (a wristwatch) rather than floating on the screen. |
| Safe area | The margin kept clear at the screen edges. |
| Key cap | A small picture of a keyboard key. |
| Waypoint | A marker showing where to go. |
| Reticle | The small dot or cross at the screen centre. |
| FOV / FOV kick | How wide the camera sees. Widening it briefly makes speed feel greater. |
| Spring arm | The invisible stick holding the camera behind the hero. It shortens when a wall is in the way. |
| Camera lag | The camera trailing slightly behind the hero so motion feels smooth. |
| Trauma (shake) | A number that goes up on impacts and fades, controlling how much the screen shakes. |
| Hit stop | A tiny freeze on impact to give it weight. |
| Head bob | The camera bouncing with footsteps. |
| Acceleration / deceleration | How quickly the hero reaches full speed or stops. |
| Coyote time | A short grace period where you can still jump just after running off a ledge. |
| Input buffer | Remembering a button press for a moment so a slightly early press still counts. |
| Jump cut | Letting go of jump early gives a shorter hop. |
| Dead zone | The small stick movement that is ignored so a worn controller does not drift. |
| Clip | One recorded motion, such as "jog". |
| AnimationPlayer | Godot's simple player for single clips. |
| AnimationTree | Godot's system for mixing and switching clips by rules. |
| Blend space | A mix of clips controlled by a number, such as speed. |
| State machine | A set of states (running, falling, landing) with rules for moving between them. |
| Crossfade | Blending smoothly from one clip to the next. |
| Additive / layered animation | Adding a small motion (a lean, carrying a box) on top of another clip. |
| Root motion | The clip itself moves the character through the world. |
| In place | The clip animates on the spot and code moves the character. |
| Stride matching | Making leg speed match ground speed so feet do not slide. |
| Foot slide | Feet skating over the ground because animation and movement speed disagree. |
| Retarget | Moving a clip made for one skeleton onto another. |
| Squash and stretch | Briefly squeezing or lengthening a character to show weight and spring. |
| Rumble | Controller vibration. |
| A/B test | Trying two versions side by side and picking the better. |
| 1% low | The frame rate during the worst moments. It shows stutter that an average hides. |

---

## 6. Questions for a GPT second opinion

These five are costly to reverse, so a second review is worth the time. Send each with this document, `ART_DIRECTION_V2.md`, and the named files. Ask for a recommendation, the main risk, and what would change its mind. Where the two reviews disagree, the tie-breaker is a measurement on the laptop or the owner's eyes, not seniority of the model.

1. **Lighting pipeline.** Levels are generated at load from JSON. Should we keep runtime generation and bake VoxelGI at load (this plan), or change the pipeline to export each level once to a saved scene with a second UV set so LightmapGI can be baked in the editor? What does each cost in tooling work, load time, download size and look, and does a hybrid (lightmaps for the shell, VoxelGI for nothing) make sense?
2. **Animation source.** For about 14 locomotion clips on the crew rig: retarget a CC0 or Mixamo base set, or author custom clips? Which gives acceptable quality soonest, what are the licence limits of each, and will retargeting survive the heroes' stylised proportions without foot and hand errors?
3. **Comic versus real.** With PBR materials, VoxelGI and volumetric light, how strong should ink outlines and halftone (`rim_overlay.gdshader`, `screen_finish.gdshader`) be so the result reads as one deliberate style and not realistic rooms with a filter on top? Ask for three reference directions and one recommendation.
4. **Sharpness versus speed at 1080p.** On a laptop RTX 4060 at 1080p, which is best for a game with thin dark outlines: FSR2 at 0.77, native with TAA, or FSR2 at 1.0 as anti-aliasing only? What artefacts should we look for in the A/B, and should the default differ at 1440p?
5. **Sprint lesson and the first minute.** Is a gate that cannot be passed without sprinting the right fix, or does a fail state in minute two risk frustrating a first-time player more than it teaches? Review the table in 1.4 and propose any reorder that brings the fusion moment earlier without overloading the player.

---

## 7. Risks and what not to do

Risks:
- **Polish before play.** Rendering work is satisfying and endless. Moves 1 to 3 are small and fix what the owner actually hit. Do them first and get a new playtest before starting move 5.
- **Frame budget creep.** Every item in section 2 is cheap alone. Together they can pass 10 ms. The gate in 2.10 must exist before VoxelGI and volumetrics go in.
- **VoxelGI leaks and bake time.** Thin walls leak light; large volumes bake slowly. Thicken walls first, split volumes by wing, cache the result.
- **Asset style drift.** GPT-made models at 60k triangles with scanned-looking textures next to code-built walls with flat colour will look like two games. Give GPT one material sheet (texel density, roughness ranges, palette, bevel size) and reject assets that ignore it.
- **Video memory.** 8 GB on the laptop. 2K textures everywhere plus VoxelGI data plus a 4096 shadow atlas adds up. Track VRAM in the perf log; alarm at 6 GB.
- **Animation is the long pole.** Move 4 is the largest and depends on GPT clip quality. Start the clip request now; the tree can be built against the three existing clips and filled in as clips arrive.
- **Co-op readability.** Darker, moodier lighting can hide teammates and guards. `player_readability.gd` rim light must be re-checked after every lighting change. Guards and crew must be readable at 20 m in the darkest room.
- **Two directors.** Two AI reviewers can produce two plans. This document stays the single source of direction; GPT opinions are folded in here by edit, with the date, not kept as parallel documents.

Do not:
- Do not turn on SDFGI at High to "fix" lighting. It costs about a third of the frame and looks worse indoors than VoxelGI.
- Do not add a stamina bar, minimap, XP bar or damage numbers. Each is another thing to read in a game about looking at your friends.
- Do not add depth of field, film grain, chromatic aberration, lens flare or motion blur during play. They hide information and cost time. Motion blur in particular fights the comic look.
- Do not use root motion for basic movement, and do not add wind-up frames before a jump.
- Do not solve "blocky" with more post-processing. It is geometry, scale and materials: bevels, real brick size, thick walls, props.
- Do not make text smaller to fit more on screen. Cut words instead.
- Do not teach two things in one tutorial step, and do not let a hint tick itself done on a key press that had no effect.
- Do not retune walk and jog physics again. They are in range; changing them now would hide whether the animation work helped.
- Do not ship any graphics change without a before and after screenshot from the same camera position, saved in `docs/screenshots/`, and a frame-time number.
- Do not trust the millisecond estimates in this document over a measurement.
