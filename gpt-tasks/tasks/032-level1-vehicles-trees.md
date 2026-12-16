Status: TODO

# 032: Level 1 realistic vehicles and street trees (TOP PRIORITY)

**Why:** the person looked at the street and the getaway truck and said the cars, vans, ice-cream truck and trees look amateur and blocky. Claude has replaced the box cars with lofted procedural vehicles (smooth body, glass, rims, lights, clearcoat) as an interim stand-in, but they are still procedural. Real, hand-finished models win over the stand-in with no code change as soon as a file with the right id lands. This is the person's most visible street complaint, so do it right after 030 and 018.

**Read first:**
1. `docs/CLAUDE_STATUS.md` and `docs/MASTER_PROMPT.md`.
2. `docs/ART_DIRECTION_V2.md`: sections 3b (scale sheet: sedan 4.6 x 1.85 x 1.45), 4 (asset rules), 6 (performance). Rows F12 (vehicles) and F13 (vegetation) in the fix list say what "done" looks like.
3. `game/art/props/env_assets.gd` (lookup rules) and `game/art/props/vehicle_factory.gd` (the current stand-in: copy its sizes, wheel positions and orientation exactly).
4. Compare with `gpt-tasks/tasks/018-realistic-environment-batch1.md` and `026-level1-props.md`: same file format, same validation.

## Style
Semi-realistic, true scale, pushed 10-15% chunkier than life, smooth curved body panels (no faceted flat sides), panel gaps and door seams, wheel arches with real depth, soft bevels, a little wear and road grime. Night-time wet street: paint is clearcoat with roughness 0.25-0.4, glass roughness 0.05, tyres rubber matte. Not low-poly, not toy-like, no logos or real brands (invent badges, leave plates blank). Meshy or any image-to-3D tool is allowed, and Meshy reference images are welcome (put them in `game/assets/models/env/<id>/ref/`): use them to get the silhouette, then retopologise to the budget and fix scale by hand. Raw AI meshes with noisy surfaces or wrong scale are rejected. Output must be original work or CC0; no ripped game assets.

## Make (in this order)
Folder and file names are the ids. Lookup is `game/assets/models/env/<id>/<id>.glb` plus `<id>.meta.json` in the same folder. The game asks for `<kind>_<variant>` first, so these ids are exact. Forward is +X, width along Z, origin at the feet (centre of the footprint), Y up, scale applied.

| id | size L x W x H (m) | LOD0 tris | notes |
|---|---|---|---|
| `car_0` | 4.5 x 1.8 x 1.45 | 14000 | sedan, red paint. Also `car_1` to `car_5`: same mesh, other paint (blue, cream, forest green, mustard, slate) as separate glbs or one glb with a `paint` material the game can tint; say which in done/032.md. |
| `car_6` | 4.0 x 1.75 x 1.5 | 12000 | hatchback (new variant, 3 doors, short tail). |
| `car_10` | 4.9 x 1.95 x 1.9 | 16000 | passenger van / people carrier with sliding door and roof rails. Also `car_11` in cream. |
| `car_20` | 5.4 x 2.0 x 2.5 | 17000 | box delivery van, cab plus cargo box, rear doors, roof vent, blank side panel for a logo decal. |
| `laundry_van_0` | 5.0 x 2.4 x 2.6 | 18000 | the laundry van parked on the street: white box van, blue stripe, porthole "washing machine" window on the flanks, pallet ramp. |
| `laundry_van_1` | 5.0 x 2.4 x 2.6 | 18000 | the crew's getaway van used in the cinematics: navy with gold stripes. Sliding door on the +Z flank at x = -0.45 (1.5 m wide, 1.75 m tall; the cinematic code lays a door slab over it), so leave that panel flat. |
| `laundry_van_2` | 4.5 x 2.2 x 2.4 (cone adds 1.6) | 20000 | the ice-cream truck, the getaway vehicle. Navy box body, cream cab, pink and orange stripes, serving window on +Z with a counter and striped awning, menu board, speaker horns, a big cone with two scoops on the roof (cone as a separate node `cone` so it can be lit). Roof cone must not exceed 4.0 m total height. |
| `armoured_transport` | 5.6 x 2.3 x 2.6 | 18000 | new: armoured cash truck for later levels; slab sides, gun ports, bar-grilled windows, steel wheels guards. |
| `tree_0` | crown 5.5 diameter, 8-9 tall | 9000 | street plane tree, deep green. Trunk with root flare, tapering, forking at least twice, visible branches, crown of individual leaf clusters with gaps showing sky. Foliage as alpha-cutout cards (atlas, 8 cm leaves) so the existing wind shader can still be applied: put foliage in a separate surface named `foliage`, vertex colour R = wind weight (0 at trunk, 1 at the tips). |
| `tree_1` | as `tree_0` | 9000 | rust-coloured autumn variant. |
| `tree_2` | 4.5 diameter, 6-7 tall | 7000 | smaller lime/linden for the shop side. |
| `bush_hedge` | 1.2 x 1.0 x 1.2 | 2500 | planter hedge (foliage surface as above). Also `bush_round` 0.9 diameter. |

## Per-asset requirements
- **Wheels as separate nodes:** every vehicle has four child nodes named `wheel_FL`, `wheel_FR`, `wheel_RL`, `wheel_RR`, each with its pivot at the wheel centre and the axis along Z, so the code can spin and steer them (the escape ride and cinematic van roll). The body is one node `body`. Wheels: tyre with sidewall text-free tread pattern, rim with spokes, hub, brake disc visible behind the rim. Wheel arches must be real openings in the body.
- **Glass:** separate surface named `glass` (transparent, tinted, roughness 0.05), interior visible through it (dash, seats, steering wheel), with a dark interior so it reads at night. Lights are separate surfaces: `headlight` and `taillight` (emissive, so the game can drive intensity), `indicator` amber. Include grille, bumpers, mirrors, door handles, a licence plate (blank).
- **Triangle budget:** the LOD0 figure above is a hard ceiling for the whole vehicle including wheels. LOD1 about 40%, LOD2 about 15%. Name the meshes `<id>_LOD0`, `<id>_LOD1`, `<id>_LOD2` in one glb (only LOD0 goes into the batched street mesh; LOD1/2 are for distance).
- **Textures:** PBR, one material set per asset (paint, glass, rubber, chrome, light), packed as albedo (sRGB), normal (OpenGL +Y), ORM (R occlusion, G roughness, B metallic). 2K for vehicles, 1K for trees and bushes. Embed in the glb. No 4K. Paint must be a clean tintable colour (no baked reflections or baked shadows).
- **Pivot and orientation:** as above. Nose towards +X. Vehicle sits on y = 0 with tyres touching the ground; no rotation baked in.
- **No collision meshes in the glb.** Put collision in the meta file (one box for a car; two for vans with a cab and cargo box):
```json
{"collision": [{"center": [0, 0.75, 0], "size": [4.4, 1.5, 1.85], "rotY": 0.0}],
 "footstep": "metal", "tris": {"LOD0": 14000, "LOD1": 5600, "LOD2": 2100}, "lods": 3, "bounds": [4.5, 1.45, 1.8]}
```
  The collision boxes must stay inside the same footprint as the procedural stand-in (sedan 4.4 x 1.85, van 4.9 x 1.95, delivery 5.4 x 2.0) so no route, spawn or plant spot changes. Trees: trunk box 0.5 x 3.5 x 0.5, `"footstep": "wood"`. Bushes: no collision.
- **Preview:** `game/assets/models/env/<id>/preview.png`, 1024 px, neutral light, 3/4 view, plus `preview_side.png` for vehicles.
- **Script:** your Blender or processing script under `tools/blender/env/`.

## Validation (all must pass before you mark DONE)
1. Measure each glb bounds: within 3% of the table size; wheels sit on y = 0.
2. Count tris per LOD against the budget.
3. `godot --headless --path game --import` prints no error for your files.
4. `godot --headless --path game -s res://tests/test_vehicle_overlap.gd` still passes (it uses the footprints in `VehicleFactory.footprint`; yours must match them) and `-s res://tests/test_decor_collision.gd` passes.
5. Load check: `EnvAssets.has("<id>")`, `EnvAssets.meta("<id>")`, `EnvAssets.collision("<id>")` for every id, and a windowed (lavapipe) run where `load("res://assets/models/env/<id>/<id>.glb").instantiate()` returns a node with `*_LOD0` meshes. Render the street with the lavapipe screenshot tool `game/levels/level_01/tools/screenshot_vehicles.tscn` and attach before/after.
6. Look at your own previews. If a car looks like a box with a texture, or a tree looks like a ball on a stick, redo it.

## Done when
Every table asset is present with glb, meta.json and preview, within budget, importing cleanly. Write `gpt-tasks/done/032.md` (under 15 lines): ids delivered, tris per asset, texture sizes, Meshy prompts and reference image names, what you edited by hand, anything missing. Open a PR into `claude/project-thread-ruot4w`, set the Status line to `DONE (PR #n)`, and add your line under "GPT/Codex work" in `docs/CLAUDE_STATUS.md`.
Never edit anything under `game/` except `game/assets/models/env/`.
