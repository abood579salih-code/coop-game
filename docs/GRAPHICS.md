# CAPERS: Graphics, scenery and game-feel bible

The person's direction (2026-12-15): "go with the GPT look", make it look pleasing and high quality, improve scenery, physics, mechanics and movement. GPT/Codex owns character models, skeletons and animations; Claude owns everything else visual.

## Art direction
- **Characters:** stylized semi-realistic PBR (the codex/crew heroes). Big readable silhouettes, saturated outfits.
- **World:** stylized PBR to match. Real materials (marble, brass, velvet, wet asphalt, brick, glass), slightly exaggerated shapes, bevelled edges, no flat untextured surfaces.
- **Mood:** a heist at night. Cool blue moonlight and ambient, warm sodium streetlights and interior tungsten, saturated accent light from villain branding (red) and gold trim. Light leads the eye: the objective is always the brightest, warmest thing in view.
- **Value structure:** dark frames, mid-tone walls, bright focal points. Players must always pop from the background (rim light from the camera side, outline of player colour optional).
- **Street (Act 1):** a downtown block at night after rain. Wet reflective asphalt with puddles, kerbs, sidewalk tiles, streetlights with light pools, parked cars, trees, benches, bins, neon shop signs, a city skyline backdrop with lit windows, a night sky with clouds and a moon.
- **Lair / museum (Act 2):** The Collector's museum: marble floors, panelled walls, gold trim, red velvet ropes, glass display cases lit from inside, paintings with picture lights, statues, a grand atrium with a skylight and god rays, and a vault of polished steel.
- **Getaway (Act 3):** alarm red rotating lights, dust and debris, sparks, camera shake.

## Performance budget (RTX 4060 laptop, 1080p, 4 players, must hold 100+ FPS, High preset)
| Item | Budget |
|---|---|
| Draw calls (visible) | under 1,500 |
| Visible triangles | under 2 M (characters about 80k of that) |
| Shadow-casting lights in view | 1 directional + at most 8 omni/spot with shadows; the rest shadowless |
| Dynamic lights in view | under 64 (clustered) |
| Post-processing | SSAO + SSIL (half res) + glow + AgX + volumetric fog (low density) + SSR only on wet street at High |
| GI | No SDFGI on High; VoxelGI or ReflectionProbes per room if it fits the budget |
| Repeated props | MultiMesh or shared meshes; visibility ranges (HLOD-style) on small props |
| Textures | generated or procedural, 1k max per material, VRAM compressed |

Quality presets: Low / Medium / High (default) / Ultra, chosen in a Settings menu and saved. Ultra may add SDFGI, higher shadow resolution and full-res SSIL; it does not have to hold 100 FPS.

## Ownership (parallel workstreams)
| Stream | Owns | Must not touch |
|---|---|---|
| Rendering & lighting | `project.godot` [rendering] section, `game/render/`, Settings menu, per-level lighting rigs, sky, post | gameplay scripts, `game/art/` |
| Environment art | `game/art/` (materials, shaders, prop library, dressing), street and museum set dressing | `project.godot`, player/camera code |
| Movement, physics, feel | `game/player/player.gd`, `player_camera.gd`, `game/feel/`, `project.godot` [physics] section, network interpolation | rendering settings, `game/art/` |
| Character models | GPT/Codex | everything under `game/` except `game/assets/models/` |

## Verifying
- Screenshots: see `docs/MASTER_PROMPT.md` "Seeing your work". Every stream saves before/after shots to `docs/screenshots/<stream>/`.
- Gameplay groups, collision and the gameplay test suite must not change behaviour: `tools/run_tests.sh` stays green.
- Perf: the person runs `tools\run_perf.bat` on the laptop; we also log draw calls and primitive counts from `Performance` monitors in a scripted camera flythrough here.

## Rendering and lighting (as built)
Code: `game/render/`. `LevelLighting.apply(world, level)` (called from `World._ready()` after `LevelDressing`) replaces the level's generated `Lighting` node and any `WorldEnvironment` with a `LightingRig` child: procedural night sky (`night_sky.gdshader`: gradient, city glow, stars, moon, clouds), AgX environment, moon directional light (2 or 4 cascades), practical lights, reflection probes, alarm beacons. Rigs exist for `level_01`, `slice` and a default for the labs and test level. Everything returns early under the headless display driver.

- **Presets** (`graphics_settings.gd`, autoload `Gfx`, saved to `user://settings.cfg`, Settings button on the main menu, `--quality=low|medium|high|ultra` overrides for one run without saving):

| | Low | Medium | High (default) | Ultra |
|---|---|---|---|---|
| AA | FXAA | SMAA 1x | TAA + FSR2 | MSAA 4x + TAA |
| Render scale / upscaler | 75% FSR1 | 100% | 77% FSR2 (about 1478x832 at 1080p) | 100% |
| Shadowed omni/spot lights (cap) | 3 | 5 | 8 | 12 |
| Moon cascades / distance | 2 / 50 m | 2 / 70 m | 2 / 90 m | 4 / 120 m |
| Shadow atlases, soft filter | 2048 hard | 4096 soft low | 4096 soft med | 8192 soft high |
| SSAO / SSIL / SSR | off | SSAO low | SSAO med, SSIL half res, SSR 24 steps | SSAO high, SSIL full res, SSR 48 steps |
| Glow, depth fog | on | on | on | on |
| Volumetric fog | off | off | on (density 0.007, 80x80x64) | on |
| GI | none | probes | probes | probes + SDFGI |
| Reflection probes | off | on | on | on |
| Film finish (grain, vignette, edge aberration) | off | light | full | full |
| Wet street ripples + drizzle | off | off | on | on |
| Contact shadows (moon), AreaLight3D panels, lamp/skylight fog shafts | off | off | on | on |
| Mesh LOD threshold (px) | 3 | 2 | 1 | 0.5 |
| Light distance fade | 0.6x | 0.8x | 1x | 1.4x |

  Also in Settings: vsync (off by default), max FPS (uncapped by default), render scale override.
- **Lights from the art's markers:** `LevelLighting._hint_lights()` places one real light per `LightHint_*` marker the art stream emits: street lamps become downward sodium spots (shadows only on the 4 lamps nearest the spawn points), chandeliers warm omnis (the gallery one holds a shadow slot), neon signs small tinted shadowless omnis. The rig no longer places its own lamp lights, so each lamp, chandelier and sign has exactly one light, at its prop. With `--no-art` (or headless) there are no markers and so no such lights.
- **Light budget:** shadow slots are handed out by priority (`shadow_priority` on `LightingRig.omni/spot`), so the level never has more than the preset's cap of shadowed omni/spot lights. Street lamps and picture lights are spots (one shadow pass). Every light has `distance_fade_enabled`. Level 01 has about 80 lights (about 11 lamps, 9 neon, 8 chandeliers), none static-baked.
- **VoxelGI:** not used. It must be baked in the editor into a saved resource, the museum geometry is generated at load, and thin 2 m walls leak. Interiors use one interior `ReflectionProbe` per room (update once) whose constant ambient colour replaces the cold outdoor ambient; Ultra adds SDFGI.
- **Alarm:** the rig follows `Game.alarm_level_changed` and `Game.phase_changed`. Alarm 1 gives beacons at 60%, alarm 2 or GETAWAY at 100%: red rotating beacons (two opposed shadowless spots each, 6 to 9 per level) plus a grade shift (red-tinted ambient and fog, saturation and contrast up, moon desaturated). `--force-alarm` on the command line forces it for screenshots.

### Hooks (to be wired by the player/character code)
- `PlayerReadability.apply(model_root: Node, color: Color, strength := 1.0)` in `game/render/player_readability.gd`: sets a fresnel rim `material_overlay` (`rim_overlay.gdshader`, additive, unshaded, depth-write off) on every `MeshInstance3D` under `model_root`, tinted a pale version of the player colour. Call once after the crew model is instantiated, for local and remote players. Meshes with meta `no_rim` are skipped; `strength = 0` removes it. Costs one extra draw call per mesh surface.
- `PlayerReadability.add_fill_light(player: Node3D, color: Color, energy := 0.7)`: a small shadowless omni at head height that keeps the character readable in dark corners. Optional, one per player.
- Both are no-ops headless.

## Environment art (materials, props, dressing, backdrop)
Code lives in `game/art/`; everything is skipped headless and with `--no-art`. Collision and gameplay groups are never touched.
- **Textures** are procedural and committed: `python3 tools/art/gen_textures.py` writes `game/art/textures/<name>_{a,n,r}.png` (albedo, OpenGL normal, roughness; 512 px, asphalt 1024; tileable, deterministic). Marble tile (grout), black/white marble, dark wood panel, brass, velvet, wallpaper, concrete, plaster, brick, wet asphalt (puddle roughness for SSR), sidewalk, kerb, brushed steel, painted metal, gravel, terrazzo, carpet.
- **Materials**: `ArtMats.get_mat("marble")` etc. (`game/art/materials/art_mats.gd`). Textured ones use world-space triplanar UVs, `meters` = world size of one repeat, so tiling matches on any box. `ArtMats.paint(color)` for plain painted props. `ArtMats.for_graybox` / `graybox_name` map a gray-box colour to a neutral PBR material (labs, test level).
- **Assignment** (`dress/surface_dresser.gd`, rules in `dress/dress_profiles.gd`): static boxes are merged into chunk meshes with per-face materials. Walls are classified per 2 m segment: facade brick outside, per-room interior (wallpaper + wood dado + brass chair rail + cornice in gallery/atrium/mezzanine, plaster, concrete, steel in the vault and laser hall), floors by room (marble, terrazzo, carpet, steel...), roofs gravel, ceilings plaster. Bodies that other code frees or hides (collapse floors, gates, statue parts, props) keep their own mesh and get a `material_override`.
- **Props** (`props/prop_factory.gd`, `PropFactory.mesh(kind, variant)`): streetlamp, bench, trash_bin, hydrant, bollard, cone, tree (2 variants), car (variants 0-5 sedan colours, 10-15 van/SUV), laundry_van (stands in for the gameplay LaundryVan box), neon_frame, shopfront, museum_front, rooftop_unit, stanchion, rope, frame (5 abstract paintings), plinth, statue (variant 1 = The Collector, a 10.5 m sculpted marble figure with brass crown and cape over the atrium statue's collision boxes, whose meshes are hidden; variant 0 = the same figure at 26% for the gallery and lair), potted_plant, chandelier, museum_bench, display_case, vault_ring. Built once with `MeshKit` (chamfered boxes, lathes, tapered limbs, tubes, blobs, foliage cards, window panes). Repeated street furniture is MultiMesh (lamps, trees, bollards); all other decor is baked into chunk meshes by `PropBatcher`.
- **Windows** (`shaders/window_pane.gdshader` + `window_room.gdshaderinc`): facade windows and shop displays are interior-mapped fake rooms behind glass (box room, one lamp, curtains or blinds, sometimes a silhouette or a TV glow, shelves with goods in shops), emission capped under the glow threshold so nothing clips to white. `MeshKit.pane()` writes UV (metres) and seed/size into the vertex colour. The skyline (`city_building.gdshader`) uses the same room function with a flat fallback under 8 px per cell (no shimmer).
- **Trees and plants** (`shaders/foliage.gdshader`, `materials/leaf_texture.gd`): crowns are clumps of alpha-cut leaf-sprig cards (generated texture) with spherical smoothed normals, dark green or rust vertex tints and a wind sway weighted by height; trunks are dark gravel-normal bark with limbs. Still MultiMesh (2 draws per variant).
- **Ceilings** (`dress/ceiling_dresser.gd`): coffered grids with brass fillets and recessed emissive panels (gallery, lobby, atrium ground and mezzanine ring), stepped cornices with a glowing cove, long recessed light strips and ring beams for the steel rooms (laser hall, vault, security), and a mullioned skylight frame. One mesh per room group, shadows off.
- **Collision** (`dress/decor_collision.gd`): cars, benches, bins, hydrants, bollards, lamp poles, tree trunks, display cases, plinths, stanchions, decorative statues and plants get simple box bodies on physics layer 5 "decor" (value 16), grouped per 24 m chunk and footstep surface, group `decor`. Players add that bit to their mask (one commented line in `player.gd`); guard sight rays (`los_mask` 1) and guards (mask 1) ignore it. It is built on every peer, headless and `--no-art` included: the dressers run their placement code with `DecorCollision.visuals = false` (no meshes, no materials), so all peers agree. `tests/test_decor_collision.gd` checks identical boxes with and without visuals, clearance round every spawn, plant spot, canister, lever, door, exit zone and guard patrol point, and the navmesh routes from the spawn to the prize, exits and canisters.
- **Footstep surfaces** (`dress/surface_tags.gd`): floors and props dressed with wood, metal (steel, brass, painted) or carpet get the `surface` meta (`wood`, `metal`, `soft`) on the collision bodies the player's floor ray hits; marble, terrazzo, asphalt and gravel stay the default concrete. Decor bodies carry theirs too.
- **Dressers**: `Level01Dresser` (Gala Street, facade windows, entrance, museum interior, roof units), `SliceDresser` (slice street + lair), `StreetDresser` (ground overlays, lamps, trees, furniture, parked cars from a street frame; keeps clear of spawns, plant spots, exits, van, news box), `Backdrop` (MultiMesh skyline with `shaders/city_building.gdshader`: world-space window grid, about a quarter of windows lit; plus a row of shopfronts with neon signs facing the street).
- **Budget**: see docs/PERFORMANCE.md for the numbers per viewpoint; the art stream's contribution measured with `tools/shots.sh level_01 out 1600x900 --perf-log` minus the same run with `--no-art` is 180 to 310 draw calls per viewpoint (shadow passes included), under the 700 target.

### LightHint convention (for the lighting stream)
Props that need a real light carry a `Marker3D` named `LightHint_<kind>` as a child of a holder `Node3D` at the prop's position, with metadata `kind` (String), `color` (Color), `energy` (float, omni energy), `range` (float, metres). The art stream never adds lights itself; `LevelLighting._hint_lights()` turns each marker into one real light (lamp energy x 2.6 as a spot, chandelier x 0.75, neon x 1.5). Kinds emitted today:
| kind | where | colour / energy / range |
|---|---|---|
| `streetlamp` | `ArtDressing/StreetDressing/StreetLamps/Lamp<N>/LightHint_streetlamp`, at the lamp head | warm 1.0,0.72,0.4 / 6 / 13 |
| `chandelier` | `ArtDressing/MuseumProps/Chandelier/LightHint_chandelier` (gallery, atrium x4, lobby) | warm 1.0,0.82,0.55 / 4 to 6 / 16 |
| `neon` | `ArtDressing/ShopRow/LightHint_neon_<N>`, 0.8 m in front of each shop sign | the sign colour / 1.5 / 6 |
Find them with `world.find_children("LightHint_*", "Marker3D", true, false)`. Lamp, chandelier and neon meshes are emissive too, so the light only adds the pool on the ground.


## Look pass v3 (graphics stream, 2026-12-16)
Shots before/after: `docs/screenshots/v3/` (`before_*.jpg` are the old look). Tool: `tools/art/shots_gfx.json` (`--shots=` view list).
- **Grade** (`render/color_grade.gd`, `screen_finish.gd/.gdshader`): a procedural 32^3 3D LUT feeds `Environment.adjustment_color_correction` (blacks lifted about 2%, teal in shadows, warm upper mids, neutral whites, mild S-curve; three flavours: street, interior, vault, swapped per exposure zone). AgX `tonemap_agx_white` 7.0 and `tonemap_agx_contrast` 1.15 (properties exist in 4.8: `ClassDB` check). `ScreenFinish` (CanvasLayer -1, below the HUD) adds vignette 0.15, grain 0.025, edge aberration 0.0014, stronger vignette in alarm; preset key `finish`. The HotSpudLab post-effect stack was not vendored: it is a compute `CompositorEffect` stack, a LUT plus one canvas pass is cheaper and needs no add-on.
- **Materials**: 14 CC0 ambientCG sets at 1K (marble, asphalt, brick, wood, plaster, concrete, kerb, sidewalk, limestone, terrazzo, gravel, carpet, velvet; checker marble composited from two). Licence record and sources: `game/art/textures/CREDITS.md`, `LICENSE-CC0.txt`; re-create with `tools/art/fetch_cc0.py`. `ArtMats` loads `<name>_{a,n,r}.jpg` first, then the generated `.png`. Brass, steel, painted metal, wallpaper and the decal atlas are still generated.
- **Wet street**: `art/shaders/wet_asphalt.gdshader` (material "asphalt"): world-XZ asphalt set, noise puddle mask (near-mirror, roughness 0.03, flattened normal), damp sheen with clearcoat, ring ripples when `rain` (preset key). `render/rain_fx.gd`: 1,600 additive streak particles that follow the camera outdoors only. SSR keeps 24 steps (High) / 48 (Ultra); the street probe is unchanged.
- **Light shafts / area lights / contact shadows**: `LightingRig.lamp_shaft()` (cone `FogVolume` under every street lamp, density 0.06) and `box_shaft()` (atrium skylight column, density 0.028); lamp spots carry `light_volumetric_fog_energy` 1.5. `LightingRig.area_panel()` makes `AreaLight3D` ceiling panels (class exists in 4.8; properties `area_size`, `area_range`, set by name so it degrades to nothing if absent): 4 gallery, 4 lobby, 3 vault strips. Contact shadows: `Light3D.shadow_contact_shadows_allow` on the moon plus project setting `rendering/lights_and_shadows/contact_shadow/enabled`; multi-bounce AO: `rendering/lights_and_shadows/multi_bounce_occlusion/enabled`. All verified to exist in 4.8 via ClassDB / ProjectSettings property lists. Their GPU cost is INFERRED (no GPU here): measure with `tools\run_perf.bat`.
- **AA**: High is now TAA + FSR2 at 77% (buys GPU time for the above); watch for ghosting on the skinned heroes and switch with `--aa=smaa|taa|fsr2|msaa|fxaa|none` (one run, not saved) or by editing `PRESETS` in `graphics_settings.gd`. Debanding is on in project settings.
- **Decals**: grime, cracks, stains, puddle tiles and AO blobs are already baked mesh decals (`art/dress/decal_kit.gd`), so no extra `Decal` nodes were added.

## LightmapGI: bake on the RTX machine (cannot run here)
`LightmapGI.bake()` needs a GPU and is not exposed to scripting, so it cannot run headless or on the build container (software Vulkan would take 10+ minutes per small scene). Steps for the person, on the machine with the RTX 4060:
1. **Static geometry first.** The museum is generated at load by `LevelDressing`, so the editor has nothing to bake. Add (small dev task, not done yet) a debug flag that, after dressing, calls `ArrayMesh.lightmap_unwrap(Transform3D.IDENTITY, 0.25)` on each chunk mesh, sets `owner` on `ArtDressing` and the level's geometry, and saves `PackedScene` to `res://levels/level_01/level_01_static.scn`. Until that exists, LightmapGI has no UV2 and cannot bake.
2. Open `game/` in Godot 4.8, open that scene, set every baked `MeshInstance3D` to `gi_mode = Static` (the dynamic props, doors, cases and statue parts stay `Dynamic`).
3. Add a `LightmapGI` node per room group (gallery, atrium, lobby, vault) with: Quality `High`, Bounces 3, Directional on (4.8 directional specular), Use Texture Pack on, Max Texture Size 4096, Denoiser on, Interior on, Generate Probes `Subdivision 8`.
4. Set the lights that should be baked (`LightHint` chandeliers, AreaLight3D panels, picture lights) to `light_bake_mode = Static`; leave the moon, flashlights, beacons and anything gameplay-driven `Dynamic`. Baked lights drop out of the 8-shadow budget.
5. Bake (`Bake Lightmaps` in the toolbar; 10 to 30 minutes), commit the generated `.lmbake` and `.exr` files under `res://levels/level_01/`.
6. In `LevelLighting`, remove the interior `ReflectionProbe` ambient override for baked rooms (the lightmap already carries bounce light) and lower SSIL to 0.5 there; re-run `tools/shots.sh` and compare with `docs/screenshots/v3/`.
Expected: about 0.3 to 0.8 ms runtime for a large jump in realism (INFERRED, see `docs/research/GRAPHICS_RESEARCH.md` section 1).
