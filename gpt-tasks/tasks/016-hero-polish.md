Status: IN PROGRESS (codex)

# 016: Hero model final polish

**Goal:** Polish the final hero model to the quality bar in `docs/MASTER_PROMPT.md`, keeping the existing rig and bone names so animations (task 006) still work. Check `docs/crew/*.png` for the target look.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** Under 5,000 triangles, cleaner silhouette, readable face with expressions as 6 blend shapes (`happy`, `strain`, `shock`, `smug`, `sad`, `grin`), cape as separate mesh with 3 bones for sway, 4 colour variants.

**Output paths:** `game/assets/models/hero/hero_final.glb`, `tools/blender/polish_hero.py`, `game/assets/models/hero/preview_final.png` (4 colours).

**Acceptance checklist**
- [ ] Same bones as before, blend shapes present, under 5,000 tris, 4 colours in preview.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/016-hero-polish`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/016.md` written (under 15 lines, with the PR number).
