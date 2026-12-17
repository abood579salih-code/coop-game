Status: IN PROGRESS (codex)

# 013: Level 2 and Level 3 hero props

**Goal:** Props for Level 02 Borrowed Time (clocks, pendulums, ETA clock tower piece, hourglass vault door) and Level 03 Deep Sleeper (acid pool tiles, sleeping-beast nest pieces, noise-meter pillars, crates marked `Package Clive Mudge`). Read `docs/levels/` Level 02 and 03 docs.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** 10 to 14 props total across both levels, each under 1,200 tris, modular and snappable on the 2 m grid, one shared palette per level.

**Output paths:** `game/assets/models/level_02_props/*.glb`, `game/assets/models/level_03_props/*.glb`, `tools/blender/make_level23_props.py`, a preview.png in each folder.

**Acceptance checklist**
- [ ] Every prop listed in the level docs as a set piece has a model; each is within budget.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/013-level23-props`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/013.md` written (under 15 lines, with the PR number).
