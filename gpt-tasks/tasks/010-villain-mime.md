Status: TODO
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.
Status: DONE (PR #58)

# 010: Villain model: the Mime

**Goal:** Final model of the Mime (appears in the Level 1 story layer, see `game/levels/level_01/story/` README for how it is used; read only).

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** About 1.8 m, under 4,000 triangles. Clips: `idle`, `walk`, `invisible_wall`, `point_accuse`, `bow`.

**Output paths:** `game/assets/models/villains/mime/mime.glb`, script, `preview.png`.

**Acceptance checklist**
- [ ] Same checklist as task 007 with the 4,000 tri budget.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/010-villain-mime`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/010.md` written (under 15 lines, with the PR number).
