Status: TODO

# 022: Level 1 hero props, batch 2

**Why:** task 018 covers the first batch (A1 to A12 in `docs/ART_DIRECTION_V2.md` section 4: statue, portico, sedan, box van, trees, streetlamp, classical kit, facade kit A, stair kit, vault door, museum set, street set). This batch is the second table in that section, trimmed to what Level 1 (the museum heist) actually shows. Do not remake anything 018 lists.

**Read first:** `docs/CLAUDE_STATUS.md`, `docs/ART_DIRECTION_V2.md` (section 3b scale sheet, section 4 second table, section 6 performance), `docs/design/reviews/LEVEL_01_REVIEW.md` (what rooms need dressing), `docs/design/LEVEL_01_MOMENTS.md` (hero moments), `docs/levels/level_01_opening_night.md`.

**Make** (priority order, same sidecar rules as 018):
1. `vault_set`: deposit-box wall panel 2 m, steel rib, gold bar pallet, pedestal, keypad, lever. (The prize artefact belongs to task 012; skip it.)
2. `sculpture_set`: 3 marble busts, 2 small bronzes, urn (sit on the A11 plinths).
3. `decor_set`: potted palm, planter hedge, ottoman, reception desk, ceiling rose, truss node, velvet curtain.
4. `doors`: museum double door, service door, glass lobby door (leaf separate from frame, hinge pivot).
5. `clutter_set`: bin bags, cardboard boxes, crates, pallets, newspapers, bottles (one 1K atlas).
6. `debris_set` for the collapse act: rubble chunks, broken column drum, ceiling slab.
7. `trim_sheet_interior` and `decal_atlas_interior` textures (2K each).

**Output paths (only these):** `game/assets/models/env/<asset_id>/<asset_id>.glb` (Y-up, 1 unit = 1 m, pivot per the doc), `<asset_id>.meta.json` sidecar (`{"collision":[...],"tris":N,"lods":N}`), `<asset_id>/preview.png`, scripts under `tools/blender/env/`. Textures under `game/assets/models/env/textures/`. Do not edit other files under `game/`; Claude wires props into the level.

**Done when (acceptance):** every item above has glb, meta.json and preview; each within its triangle budget from section 4; each imports cleanly in Godot 4.8; total new texture memory under 40 MB; `gpt-tasks/done/022.md` lists asset, tris, texture size and any asset you skipped and why. Open a PR into `claude/project-thread-ruot4w`.
