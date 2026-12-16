Status: TODO

# 021: Level 1 realistic props (museum, dock, vault, street)

**Why:** the person says the floors, walls, doors and props in the level 1 museum look too simple. Claude dresses every room with procedural stand-ins today. Replace them with real, detailed models, starting with the museum crowd-control and display pieces. Any id you deliver wins over the stand-in with no code change.

**Read first:**
1. `docs/CLAUDE_STATUS.md` and `docs/MASTER_PROMPT.md`.
2. `docs/ART_DIRECTION_V2.md`: sections 3b (scale sheet), 4 (asset rules) and 6 (performance).
3. `docs/art/LEVEL_01_PROP_WISHLIST.md`: sizes, jokes and rooms for every story prop.
4. `game/art/props/env_assets.gd`: the exact lookup rules your files must satisfy.

## Style
Semi-realistic, true human scale (metres, Y up, front faces +Z), pushed 10-15% chunkier than life, softly bevelled (2-3 cm), subtle wear in crevices and on edges, no baked shadows, no text or logos (labels are added in code). Not low-poly, not toy-like. The heroes set the bar.
Meshy or any image-to-3D tool is allowed. Use reference images, keep the style prompt in section 4 of the art doc, then retopologise to the budget and fix the scale by hand. Raw AI meshes with noisy surfaces or wrong scale are rejected. Output must be original work or CC0; no ripped game assets, no real brands.

## Make (in this order)
Folder and file names are the ids. Lookup is `game/assets/models/env/<id>/<id>.glb` plus `meta.json` (or `<id>.meta.json`) in the same folder.

| id | size W x H x D (m) | LOD0 tris | notes |
|---|---|---|---|
| `stanchion` | 0.35 x 1.0 x 0.35 | 2000 | brass post, weighted base, domed top. Pivot at floor centre. Hook ring for the rope. |
| `rope` | 1.5 x 0.9 x 0.08 | 1200 | velvet rope, red, catenary sag, brass end clasps. Spans exactly 1.5 m between posts. Also deliver `rope_2m` at 2.0 m. |
| `plinth` | 0.6 x 1.1 x 0.6 | 1500 | marble museum plinth with plinth cap and base moulding. Also `plinth_low` 0.6 x 0.6 x 0.6 and `plinth_tall` 0.5 x 1.4 x 0.5. |
| `display_case` | 0.9 x 1.9 x 0.9 | 3000 | glass vitrine on a dark wood base, brass frame, interior light strip. Glass as a separate surface named `glass` (transparent, roughness 0.05). Also `display_case_low` 1.2 x 1.0 x 0.7. |
| `museum_bench` | 1.8 x 0.5 x 0.6 | 2000 | padded leather top, dark wood frame, no backrest. Also `museum_bench_round` 1.6 diameter. |
| `crate` | 1.0 x 0.8 x 0.8 | 1200 | shipping crate, plank gaps, stencil area left blank, rope handles. Also `crate_open` and `crate_small` 0.6 cube. |
| `banner` | 1.6 x 2.8 x 0.05 | 1500 | hanging cloth banner, brass rod, tassels, folds. Wall piece: pivot bottom centre of back plane. Also `rail_banner` 1.8 x 1.4 x 0.03. |
| `forklift` | 1.15 x 2.1 x 2.5 | 3000 | yellow, scuffed, hard hat on the seat. |
| `buffet_table` | 3.0 x 1.6 x 0.9 | 3000 | white cloth with drape folds, chafing dishes, punch bowl, fruit. |
| `deposit_wall` | 3.0 x 2.4 x 0.3 | 3000 | 80 safe-deposit drawers, two hanging open. Wall piece. |

More from the wishlist if time allows (same rules, ids as in the wishlist table): `monitor_desk`, `bunk_bed`, `food_cart`, `bus_shelter`, `patio_set`, `gala_cake`, `pallet_stack`, `steel_rack`.

## Per-asset requirements
- **Triangle budget:** the LOD0 figure above, a hard ceiling. LOD1 about 40% of LOD0, LOD2 about 15%. Name the meshes `<id>_LOD0`, `<id>_LOD1`, `<id>_LOD2` in one glb (only LOD0 is used for batching, LOD1/2 are for distance).
- **Textures:** PBR, one material per asset, packed as albedo (sRGB), normal (OpenGL +Y), ORM (R occlusion, G roughness, B metallic). 1K (1024) for props under 1.5 m, 2K for hero pieces (`display_case`, `forklift`, `buffet_table`, `deposit_wall`). Embed in the glb. No 4K.
- **Pivot and orientation:** floor centre (wall pieces: bottom centre of the back plane), front faces +Z, Y up, 1 unit = 1 m, scale applied, no rotation baked in.
- **No collision meshes in the glb.** Put collision in `meta.json`:
```json
{"collision": [{"center": [0, 0.55, 0], "size": [0.6, 1.1, 0.6], "rotY": 0.0}],
 "footstep": "wood", "tris": {"LOD0": 1500, "LOD1": 600, "LOD2": 220}, "lods": 3, "bounds": [0.6, 1.1, 0.6]}
```
  Use 1 to 4 boxes per asset. Decor with no collision (rope, banner, crate_small): `"collision": []`. `footstep` is one of `wood`, `metal`, `soft`, or omit.
- **Preview:** `game/assets/models/env/<id>/preview.png`, 1024 px, neutral light, 3/4 view.
- **Script:** your Blender or processing script under `tools/blender/env/`.

## Validation (all must pass before you mark DONE)
1. Measure each glb bounds: within 3% of the table size.
2. Count tris per LOD against the budget (Blender statistics or a glb parser).
3. `godot --headless --path game --import` prints no error for any of your files.
4. Load check, run from the repo root: a short GDScript that calls `EnvAssets.has("<id>")`, `EnvAssets.meta("<id>")` and `EnvAssets.collision("<id>")` for every id and prints the box counts. The glb must also load in a windowed (lavapipe) run: `load("res://assets/models/env/<id>/<id>.glb").instantiate()` returns a node with MeshInstance3D children named `*_LOD0`.
5. Look at your own previews. If an asset looks like a box with a texture, redo it.

## Done when
Every table asset above is present with glb, meta.json and preview, within budget, and importing cleanly. Write `gpt-tasks/done/021.md` (under 15 lines): ids delivered, tris per asset, texture sizes, what you used from Meshy (prompt and reference image names) and what you edited by hand, anything missing. Open a PR into `claude/project-thread-ruot4w`, set the Status line to `DONE (PR #n)`, and add your line under "GPT/Codex work" in `docs/CLAUDE_STATUS.md`.
Never edit anything under `game/` except `game/assets/models/env/`.
