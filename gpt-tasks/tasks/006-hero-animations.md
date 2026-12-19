Status: TODO
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.
Status: DONE (PR #41)

# 006: Hero animation set (all 4 personalities)

**Goal:** Give the final hero rig (from task 001 / `codex/meshy-powers`, use whichever is newer in `game/assets/models/`) a full animation library, with a personality-flavoured variant of each for the 4 heroes (see `docs/crew/README.md` for the 4 personalities).

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** Animations (each a separate named clip, looping where noted): `idle` (loop), `run` (loop), `sneak` (loop, crouched, slow), `jump`, `fall` (loop), `land`, `carry_heavy_together` (loop, 2-handed carry with a partner, prize-sized), `high_five`, `caught` (hands up), `holding_cell` (loop, slouched, bored), `victory` (loop), `busted` (dramatic freeze then slump). Personality variants: ship the base clips in one file plus per-hero overrides for `idle`, `run`, `victory` named `<clip>_<hero>`.

**Output paths:** `game/assets/models/hero/hero_anims.glb` (rig + clips, no mesh duplication if avoidable), `tools/blender/make_hero_anims.py`, `game/assets/models/hero/ANIMS.md` listing every clip name, frame range and fps (30). Each clip under 120 frames. Bone count at most 40.

**Acceptance checklist**
- [ ] All 12 clip names above present; loops are seamless (first and last pose match); clips play on the existing hero in Godot with no foot sliding at run speed 6 m/s.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/006-hero-animations`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/006.md` written (under 15 lines, with the PR number).
