Status: IN PROGRESS (codex)

# 001: Hero base character model

**Why:** every player is a hero in civvies with a cape. This replaces the gray-box capsule.

**Make:** a Blender Python script `tools/blender/make_hero.py` (run with `blender -b -P` or the `bpy` pip package) that builds and exports the model, plus the exported file.

**Spec**
- Stylized low-poly, chunky comic proportions (big hands, big head, short legs). Readable from 15 m.
- Height 1.8 m, origin at feet, Y-up, facing -Z, 1 unit = 1 m.
- Under 4,000 triangles. One material using vertex colors or a 256x256 palette texture (navy #0f1a3a, gold #f5b800, red #e63946 plus skin/cloth neutrals).
- Separate cape mesh (so it can be hidden or swapped). Hoodie + mask in civvies.
- Simple humanoid armature (hips, spine, head, arms, legs; Godot humanoid-compatible bone names) with 4 short animations: `idle`, `run`, `jump`, `high_five`.
- 4 color variants (one per player) as separate materials or a palette row each.

**Output:** `game/assets/models/hero/hero.glb`, `tools/blender/make_hero.py`, a preview render `game/assets/models/hero/preview.png`.

**Done when:** the .glb opens in Godot 4.8 with the animations listed, is under budget, and the preview shows all 4 colors.
