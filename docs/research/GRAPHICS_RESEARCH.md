# CAPERS: Graphics research (Godot 4.8, night city + museum lair)

Date: 2026-12-16. Target: RTX 4060 laptop, 1080p, 100+ FPS, 4 players. Tags: VERIFIED = source page read this session; INFERRED = from general knowledge or a search snippet only. FPS costs are estimates (INFERRED) unless noted; measure with `tools/shots.sh ... --perf-log`.

Reachability from the build container (`curl -sI`): github.com, raw.githubusercontent.com, huggingface.co, fonts.googleapis.com OK. Everything else tested returned "Host not in allowlist" (403): polyhaven.com, cdn.polyhaven.com, ambientcg.com, kenney.nl, quaternius.com, sketchfab.com, 3d.si.edu, mixamo.com, opengameart.org, itch.io, fab.com, quixel.com, fonts.google.com, dafont.com, docs.godotengine.org, godotengine.org, synty.com, assetstore.unity.com, rokoko.com, CMU mocap site. Web search/fetch (separate path) worked for reading pages, but downloads of those assets must be done by the person on their own machine, or via the mirrors in section 3.

## 1. Godot rendering features for night urban + interior

What 4.5 to 4.8 changed (all VERIFIED unless noted):
- 4.5: bent normal maps, specular occlusion from ambient light, SMAA 1x, shader baker (fewer hitches), stencil buffer. https://godotengine.org/releases/4.5/
- 4.6: SSR overhauled (realism, stability, speed; full or half res). Glow now blended before tonemapping (Screen default). AgX exposes `agx_white` and `agx_contrast`. Octahedral reflection probes (cheaper). New IK framework. https://godotengine.org/releases/4.6/
- 4.7: AreaLight3D (rectangular lights, soft shadows, good for museum ceiling panels, shop windows, neon boxes), clearcoat improvements (car paint, wet asphalt), 3D particle scale/rotation tweaks, HDR output. https://godotengine.org/releases/4.7/
- 4.8 (stable, Dec 2026): directional contact shadows, enhanced/multi-bounce AO, texture mipmap streaming (Forward+), Trail3D node, LightmapGI directional specular. https://alternativeto.net/news/2026/12/godot-4-8-adds-trail3d-streaming-and-xr-development/ and https://godotengine.org/article/dev-snapshot-godot-4-8-dev-4/ (dev snapshot text; confirm final names in 4.8 class docs).

Answers per item:
- **GI choice.** VERIFIED that LightmapGI works on low-end PCs, unlike VoxelGI/SDFGI (4.8 docs meta text, https://docs.godotengine.org/en/4.8/tutorials/3d/global_illumination/using_lightmap_gi.html). Baked light is the biggest "looks real" jump per FPS, but the museum is generated at load (docs/GRAPHICS.md), so there is nothing static to bake until the geometry is committed as scenes. Recommendation: keep SDFGI off on High; commit the museum rooms as static scenes, bake LightmapGI per room in the editor (cost about 0.3 to 0.8 ms at runtime, INFERRED), keep one reflection probe per room. VoxelGI per room is the fallback (editor bake, leaks through thin walls, about 1 to 1.5 ms per box, INFERRED).
- **Can LightmapGI bake headless or on CPU?** No. VERIFIED (forum, Calinou): `LightmapGI.bake()` is not exposed to scripting, so a headless editor cannot trigger it; baking needs a GPU, and software Vulkan (Lavapipe) is "very slow, likely 10+ minutes for a small lightmap". https://forum.godotengine.org/t/is-it-possible-to-bake-lightmapgi-node-using-headless-godot-editor/129607 . Bake on the person's RTX machine in the editor and commit the `.lmbake` and `.exr` files. This container cannot bake.
- **SDFGI** stays Ultra-only (cost 2 to 4 ms at 1080p, INFERRED). Good for the open street at night only if lamps are static.
- **Volumetric fog + shafts.** Keep low density (0.007 exists). Add `FogVolume` boxes near lamps and the skylight, and give lamps `light_volumetric_fog_energy` 1.5 to 3. Froxel 80x80x64 at volumetric_fog_length 80 m, `temporal_reprojection` on. Cost about 0.8 to 1.2 ms (INFERRED).
- **SSR / SSAO / SSIL.** SSR only on wet street (24 steps High, matches current table), now cheaper after the 4.6 rewrite (VERIFIED rewrite, cost INFERRED). SSAO radius 0.7, intensity 2.0, power 1.5, detail 0.5, horizon 0.06, half res on. SSIL half res, radius 4, intensity 0.6. Together about 1.5 to 2.5 ms.
- **Upscaling and AA.** FSR1 and FSR2 exist in the Forward+ viewport (`scaling_3d_mode`), plus TAA and SMAA 1x (4.5). VERIFIED for SMAA and nearest scaling in 4.7 notes; FSR2 presence INFERRED from the 4.x API; FSR3 is not in Godot core (INFERRED, no source found). The current High preset uses MSAA 2x; with many thin props, SMAA or TAA plus FSR2 Quality at 1080p (render 720p) is the cheap way to buy 3 to 5 ms for lights and fog. TAA ghosts with motion vectors on skinned meshes, so test heroes.
- **Decals.** Real `Decal` nodes: grime, cracks, puddle stains, posters, blood-free scuffs. Cap 32 in view (already in guardrails). Cost about 0.1 ms each cluster-bound (INFERRED). 4.8 adds decals to Compatibility (VERIFIED), irrelevant here.
- **Contact shadows.** 4.8 adds directional contact shadows (VERIFIED from the article summary). Enable on the moon `DirectionalLight3D` (property name in 4.8 class docs, not yet checked). Cost about 0.3 to 0.5 ms (INFERRED). Replaces part of the AO-blob plan in ART_DIRECTION_V2 3a.
- **Camera exposure.** `CameraAttributesPhysical` with fixed exposure (auto-exposure off), one value per zone, as V2 already says. Set `agx_white` about 6 to 8 and `agx_contrast` about 1.1 to 1.2 (INFERRED values, tune by eye; properties VERIFIED to exist). 
- **Color grading.** `Environment.adjustment_*` with a 3D LUT (`adjustment_color_correction`, a `Texture3D`). Zero cost. Tool: section 2 LUT repo.
- **Depth of field.** `CameraAttributesPractical` DOF blur is cheap only for far blur; use for cutscenes and the vault door shot, not gameplay (about 0.5 to 1 ms).
- **Motion blur.** Not in core. Add-ons in section 2. Keep strength low (4 players, 100+ FPS makes it redundant); optional on Ultra.
- **Film grain, chromatic aberration, vignette.** Tasteful values: grain 0.02 to 0.03, CA 0.0015 at screen edge only, vignette 0.15. Under 0.2 ms as one fullscreen pass.
- **Rain and wet.** Wet asphalt = low roughness (0.15 to 0.3) plus puddle mask driving roughness/normal, ripple normal flipbook, `GPUParticles3D` rain streaks near camera only (3k to 6k particles, 0.3 ms), splash particles on a few puddle quads. Reflections from SSR plus one box probe along the street.
- **Particles.** `GPUParticles3D` for steam vents, sparks, dust motes in light shafts (200 to 400 particles, unshaded, additive), Trail3D (4.8) for thrown items and capes.

## 2. Open Godot 4 add-ons and shaders (GitHub)

| Repo | What | License | Godot | Last update | Status |
|---|---|---|---|---|---|
| https://github.com/HotSpudLab/godot-post-effect-stack | Reorderable CompositorEffect stack: LUT color grading, chromatic aberration, vignette, grain, bloom, dither, outline | MIT | built and tested on 4.7/4.7.1, 4.8-dev tracked (v0.2.3) | page shows 2 commits, no date | VERIFIED (README read) |
| https://github.com/Rytelier/Godot-Color-Grading | Color grading compositor effect | not read | 4.x compositor | not read | INFERRED (search snippet only; fetch was rate limited) |
| https://github.com/sphynx-owner/Godot-Motion-Blur-Addon | Camera + object motion blur via Compositor, with sliders | MIT | needs Compositor (4.3+), version not stated | 75 commits, date not shown | VERIFIED (README read); simplified fork: https://github.com/sphynx-owner/godot-motion-blur-addon-simplified (INFERRED) |
| https://github.com/wojtekpil/godot_per_object_motion_blur | Per-object motion blur | not read | 4.3 | not read | INFERRED |
| https://github.com/etodd/godot-film-grain | Film grain plugin | not read | 4.x | not read | INFERRED |
| https://github.com/ArseniyMirniy/Godot-4-Color-Correction-and-Screen-Effects | Visual-shader color correction + screen FX | not read | 4.3, 4.4, 4.7 | not read | INFERRED (snippet) |
| https://godotshaders.com/shader/rain-puddles-with-ripples-and-reflection/ , https://godotshaders.com/shader/rain-puddles-v1/ | Puddle + ripple shaders (godotshaders.com default license is CC0 unless a page says otherwise) | CC0 default | 4.x | not read | INFERRED; host not tested from here (person downloads) |
| https://godotengine.org/asset-library/asset/5406 (Puddle System), https://godotengine.org/asset-library/asset/5495 (Weather FX Free) | Rain/puddle/weather add-ons | not read | 4.x | not read | INFERRED; licence must be checked on the page |

Caveat: the repo https://github.com/ygamestudio44-sys/godot-4.6.2_3d-compositor-based-motion-blur-effect says it was made with Claude and is experimental; treat as a reference only. Sky/clouds: the project already ships its own `night_sky.gdshader`; no add-on needed (INFERRED). Foliage wind: write a 20-line vertex shader (sin on world xz weighted by vertex color) rather than adopt an add-on (INFERRED).

## 3. Free asset libraries (CC0 / CC-BY)

| Source | License | Tier | Formats | Reachable here | Mirrors reachable here | Best picks |
|---|---|---|---|---|---|---|
| Poly Haven https://polyhaven.com | CC0 (https://polyhaven.com/license, VERIFIED via search result title; text not read) | Top: scanned PBR, HDRIs, models | glTF, FBX, blend, EXR/HDR, PNG, JPG up to 8K | No | HF datasets: https://huggingface.co/datasets/Shashipandey/polyhaven-4k , https://huggingface.co/datasets/Azily/polyhaven_outdoor (exist, VERIFIED via API; licence field empty, completeness unchecked); GitHub results were tools, not assets | Asphalt, wet cobble, brick, plaster, marble, parquet; night/city HDRIs for reflection probes; street props, furniture, plants |
| ambientCG https://ambientcg.com | CC0 (INFERRED, long-standing) | Top: PBR materials | PNG/JPG 1K-8K, some EXR | No | https://huggingface.co/datasets/nyuuzyou/ambientcg , https://huggingface.co/datasets/ChenDL09/AmbientCG_materials (VERIFIED exist; licence/coverage unchecked) | Marble, tile, metal plate, concrete, road markings, decals |
| Kenney https://kenney.nl | CC0 | Clean low-poly kits; wrong style for realism but good for blockout and UI | GLB, FBX, OBJ, PNG, fonts | No | https://huggingface.co/datasets/codepawl/kenney-glb , https://huggingface.co/datasets/rxr1/kenney-glb (VERIFIED exist) | UI packs, car kit, city kit as placeholders, input prompts |
| Quaternius https://quaternius.com | CC0 | Stylized low-poly, rigged animated packs | FBX, glTF, blend | No | GitHub hits found but unverified (e.g. a CC0 repo, 2023); treat as INFERRED | Modular sci-fi/city, Universal Animation Library for locomotion |
| Sketchfab CC https://sketchfab.com | Per-model: CC0, CC-BY (credit), others | Wide range, best realistic props | glTF | No | none | Filter "Downloadable" + CC0/CC-BY; keep an attribution file; avoid CC-NC |
| Smithsonian Open Access 3D https://3d.si.edu | CC0 | Photogrammetry, heavy meshes (need decimation) | glTF/GLB | No | none | Statues, fossils, artifacts for the museum exhibits; decimate to 20-50k tris |
| OpenGameArt, BlenderKit, cgbookcase, 3dtextures.me | mixed (check each) | mixed | mixed | No | none | Secondary; INFERRED, not read |

All licences marked INFERRED should be confirmed on the asset page before shipping. Keep a `CREDITS.md` for CC-BY items.

Best picks for a night museum + street (INFERRED, from asset-type knowledge): Poly Haven or ambientCG marble, parquet, plaster, brick, wet asphalt; Poly Haven HDRI "night street" type for probes; Smithsonian statues/artifacts as heroes; Sketchfab CC0 vending machine, benches, bins, ropes and stanchions, display cases; Poly Haven vehicles are scarce, so use Sketchfab CC0 cars at LOD 50k.

## 4. Paid options

- **Megascans.** VERIFIED (Nov 2026 report): Epic made Megascans free again "for good", licence "appears unchanged" (Epic standard asset licence), listings now say "Allows usage with AI: Yes". The article does NOT say whether use outside Unreal is allowed; it only notes Megascans was free for other engines for a few months in late 2024. https://cgchannel.com/2026/11/epic-has-made-megascans-free-again-for-good-this-time . Read the Fab licence text before using in Godot (Fab "Standard" licence historically bars use only in non-Epic engines for some Epic-only content, INFERRED; verify). Fab host is blocked here, person must check https://www.fab.com.
- **Synty-style (POLYGON packs, Unity Asset Store/Fab/Synty store).** Stylized low-poly kits; licence allows use in other engines as game assets, not resale as assets (INFERRED, not read). Does not match "semi-realistic PBR" characters; would clash.
- **Realistic kits worth money** (INFERRED): Fab/Sketchfab store modular interiors and city kits at 20 to 80 USD; check "glTF/FBX export, any engine" on the listing. Prefer one coherent museum kit over many mixed props.
- **Meshy** (already used) can generate props, but quality varies and licence follows the plan tier (check Meshy terms; INFERRED).
- Godot note: any FBX/glTF imports natively; Unreal-only formats (uasset) do not.

## 5. HUD/UI and fonts

- Fonts (all OFL, INFERRED from long-standing Google Fonts licensing; Google Fonts files live in the `google/fonts` GitHub repo, reachable for raw files via raw.githubusercontent.com, tested 200 on the OFL.txt URL for `ofl/bangers`): **Bangers** (comic titles), **Anton** and **Bebas Neue** (heist poster headers), **Permanent Marker** (handwritten notes), **Special Elite** (typewriter dossiers), **Oswald** and **Barlow Condensed** (HUD numbers), **Inter** (body). Download via https://raw.githubusercontent.com/google/fonts/main/ofl/<name>/ ; fonts.google.com itself is blocked.
- Kenney UI packs and input prompts (CC0, https://kenney.nl/assets/category:UI, person must download or use the HF mirror `codepawl/kenney-glb` which is 3D only).
- Godot UI shader/animation: https://godotshaders.com (CC0 default; halftone, comic dots, ink outline, scanline, glitch shaders; INFERRED); Godot `Tween` and `AnimationPlayer` for popups; `ShaderMaterial` on `TextureRect` for halftone damage vignette (cost under 0.1 ms). A named library such as Godot "Juicee" appears on the asset library (https://godotengine.org/asset-library/asset/5218, snippet only, INFERRED).
- Comic look recipe (INFERRED): halftone dot overlay on alarm vignette, thick off-center drop shadow on text, skewed panel borders, onomatopoeia popups ("CLICK", "ALARM") using Bangers.

## 6. Character animation

- **Mixamo.** VERIFIED (Adobe FAQ): free with an Adobe ID; characters and animations usable "royalty free for personal, commercial, and non-profit projects", video games named; not available to Enterprise/Federated IDs or China country code. FAQ says nothing on AI training or redistribution. https://helpx.adobe.com/ca/creative-cloud/faq/mixamo-faq.html . Host blocked here; the person downloads FBX (with skin, 30 fps) and retargets. Do not redistribute the raw FBX files in a public repo (INFERRED safe practice).
- **CMU mocap.** Free to use (INFERRED from CMU site terms); mirrors reachable: https://huggingface.co/datasets/codepawl/cmu-mocap-glb , https://huggingface.co/datasets/rxr1/cmu-mocap-glb , https://huggingface.co/datasets/dnaveenr/cmu_mocap (VERIFIED exist; format/licence unchecked). Raw mocap is noisy and needs cleanup.
- **Others (INFERRED, not read):** Quaternius Universal Animation Library (CC0), Kay Lousberg KayKit animations (CC0, itch.io), Rokoko free pack (check licence), Godot "Animation Library" from the Asset Library.
- **Godot 4.6+ IK.** VERIFIED: IK is built on `SkeletonModifier3D`: `IKModifier3D`, `TwoBoneIK3D` (legs/arms), `SplineIK3D`, `FABRIK3D`, `CCDIK3D`, `JacobianIK3D`, with constraints for twist and angular velocity. https://godotengine.org/releases/4.6/ , https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/ . The article does not give foot-IK steps: plan = raycast ground under each foot, move a target Node3D, set `TwoBoneIK3D` hip/knee/foot bones to it, drop the pelvis by the lower foot offset. Cost about 0.05 ms per character (INFERRED). Skeleton must be humanoid with a clean hierarchy; Meshy rigs may need bone rename via `BoneMap`/SkeletonProfileHumanoid retargeting.
- **AnimationTree.** Docs https://docs.godotengine.org/en/4.8/tutorials/animation/animation_tree.html (page body not readable by the fetch tool, so the node list below is INFERRED from the 4.x API): `AnimationNodeBlendSpace2D` for walk/run/strafe by velocity, `AnimationNodeStateMachine` with `xfade_time` and curves for jump/land/vault, `AnimationNodeBlendTree` with `Blend2/Add2` for upper-body layers (carry loot, crouch), `TimeScale` to match stride to speed, root motion via `root_motion_track`. I found no evidence of native inertialization in 4.8; use short xfade (0.1 to 0.2 s) plus smoothing the blend position with `lerp`. 4.8 adds `AnimationNodeObservers` for animation event signals (VERIFIED from dev-4 notes, name may change). Motion matching add-on: https://github.com/Remi123/MotionMatching (INFERRED, snippet only).

## 7. Top 10 actions for CAPERS (impact per effort)

1. **Color grading LUT + exposure per zone.** HotSpudLab post-effect stack or built-in `adjustment_color_correction` 3D LUT; `agx_white` 6 to 8, `agx_contrast` 1.15; grain 0.025, vignette 0.15. https://github.com/HotSpudLab/godot-post-effect-stack (MIT, VERIFIED). Cost under 0.3 ms. Huge mood gain.
2. **Real PBR materials from CC0 sets.** ambientCG / Poly Haven marble, parquet, wet asphalt, brick, plaster at 1K to 2K BC7; person downloads (hosts blocked) or pull from HF mirrors (section 3). Cost: VRAM only, within the 1 GB budget. 
3. **Wet street pass.** Roughness 0.2, puddle mask + ripple normal (godotshaders puddle shader, CC0 default) + SSR 24 steps (4.6 faster SSR, VERIFIED) + box reflection probe. About 1 ms on street only.
4. **Light shafts and AreaLight3D.** Volumetric fog stays at 0.007, add FogVolumes at lamps/skylight; use AreaLight3D (4.7, VERIFIED) for museum ceiling panels and shop windows. About 1 to 1.5 ms.
5. **Bake LightmapGI per museum room on the RTX machine.** Requires committing rooms as static scenes; no headless bake (VERIFIED). Runtime about 0.5 ms for large visual gain; also frees real lights, saving shadow slots. Do this after rooms stop being generated at load.
6. **Directional contact shadows + multi-bounce AO (4.8).** Turn on for the moon light; keep SSAO radius 0.7. About 0.5 to 1 ms. Remove AO-blob decals where redundant.
7. **Decals for grime and posters.** Cap 32 in view, distance fade 25 m; ambientCG decal sets. About 0.3 ms.
8. **Hero assets from Smithsonian/Sketchfab CC0.** Decimated statues and artifacts as museum centerpieces (3d.si.edu, sketchfab.com; person downloads). Triangle budget per V2 guardrails.
9. **Locomotion polish.** BlendSpace2D + TimeScale + 0.15 s xfade; Mixamo or Quaternius UAL retargeted; TwoBoneIK3D foot planting (4.6, VERIFIED). About 0.2 ms for 4 players.
10. **Upscaler + AA swap to buy headroom.** TAA/SMAA with FSR2 Quality (render scale 67%) on High instead of MSAA 2x; reinvests about 3 ms into items 3 to 6. Verify ghosting on skinned characters. Optional: motion blur add-on (MIT, https://github.com/sphynx-owner/Godot-Motion-Blur-Addon) on Ultra only.

## Gaps

Not read: Poly Haven licence text, Kenney/Quaternius licence pages, Fab/Megascans Godot terms, Godot 4.8 class docs (exact property names), Rytelier and film-grain repo licences, AnimationTree 4.8 page body. The container cannot reach these hosts; the person should confirm licences in a browser.
