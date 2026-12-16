Status: IN PROGRESS (codex)

# 003: Lair modular kit

**Why:** the gray-box lair will be re-skinned with this kit without changing level layout.

**Make:** Blender Python script `tools/blender/make_lair_kit.py` exporting one .glb per piece.

**Pieces (grid = 2 m, wall height 4 m)**
floor_2x2, wall_2m, wall_2m_window, wall_2m_vent (vent opening 0.4 m, Shrink-sized), doorway_2m (1 m wide door gap, too small for a Grown hero), corner, stairs_2m, vault_door (4 m round, separate rotating wheel node), power_pedestal (with glass canister as separate mesh), laser_emitter, villain_tv_screen, crate, display_jar.

**Spec:** evil-luxury villain style (gold trim, navy panels, red lights), low-poly, each piece under 1,500 triangles, origins at grid corner floor level, shared single palette material, simple box collision meshes named with the `-col` suffix so Godot builds collision.

**Output:** `game/assets/models/lair_kit/*.glb`, `tools/blender/make_lair_kit.py`, `preview.png` showing all pieces.
