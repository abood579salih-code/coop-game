Status: IN PROGRESS (codex)

# 018: Realistic environment assets, first batch (the "no more blocks" pass)

**Why:** the person says the world looks blocky and "Roblox-like" next to your realistic heroes. Your heroes set the bar. The world must match them.

**Read first:**
1. `docs/CLAUDE_STATUS.md`
2. `docs/ART_DIRECTION_V2.md`, the whole file. Section 4 is your asset list, with Meshy prompts, triangle counts, texture sizes, LODs and pivot rules. Section 3b is the scale sheet. Section 6 is the performance guardrails.
3. `docs/art/FIT_SHEET.md` (Claude writes it shortly). It gives the exact box sizes in the level that the statue, museum portico and vault door must fit. If it isn't there yet, do the assets that don't need it first.

**Make:** the **first batch** (about 12 assets) from section 4, in the order listed. Each asset needs:
- `game/assets/models/env/<asset_id>/<asset_id>.glb`: Y-up, 1 unit = 1 m, pivot as specified, with LODs (or rely on Godot LOD generation if the doc allows it). Textures: 2K max for hero assets, 1K otherwise, packed as the doc says.
- A `<asset_id>.meta.json` sidecar with `{"collision": [{"type":"box","center":[x,y,z],"size":[x,y,z]}...], "tris": N, "lods": N}`. Claude builds collision from it in code, identically on every peer. Don't embed `-col` meshes.
- A preview render `<asset_id>/preview.png`.
- Your Blender/processing script under `tools/blender/env/`.

**Don't** edit anything else under `game/`. Claude wires the assets into the levels.

**Done when:** every first-batch asset is present with its glb, meta.json and preview. Each must be within its triangle budget and import cleanly in Godot 4.8 (`godot --headless --path game --import` shows no errors for it). Then write `gpt-tasks/done/018.md` and open a PR into `claude/project-thread-ruot4w`.
