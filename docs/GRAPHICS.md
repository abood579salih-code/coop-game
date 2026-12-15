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
