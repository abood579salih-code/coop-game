Status: IN PROGRESS (codex)

# 002: The Big Guy henchman suit

**Why:** the signature mechanic. Up to 4 heroes stack inside one stolen henchman suit (Legs, Arms, Head, Hat).

**Make:** Blender Python script `tools/blender/make_big_guy.py` + exported model.

**Spec**
- 2.6 m tall bulky henchman in a villain-branded uniform with a tall silly hat. Slightly ill-fitting: visible seams, a zipper, an eyehole that's in the wrong place. Funny at a glance.
- Under 6,000 triangles, origin at feet, Y-up, facing -Z.
- Empty nodes (Godot will read them as Node3D markers) named `socket_legs`, `socket_arms`, `socket_head`, `socket_hat` where each hero's face/hands peek out.
- Armature with animations: `idle`, `walk`, `wobble` (losing balance, loops), `fall_apart` (pieces fly off), `handshake`.

**Output:** `game/assets/models/big_guy/big_guy.glb`, `tools/blender/make_big_guy.py`, `preview.png`.

**Done when:** opens in Godot 4.8 with sockets and animations, under budget.
