Status: TODO
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.
Status: DONE (PR #60)

# 011: Guard model variants

**Goal:** Make 5 guard variants from one shared rig so they are cheap: `patrol`, `heavy`, `camera_tech`, `dog_handler`, `night_manager`. Reuse the base guard silhouette in `game/assets/models/` if one exists; do not edit it.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** Each under 3,000 triangles, shared skeleton, shared 512x512 palette. Clips: `idle`, `walk`, `run`, `alert`, `search`, `stunned`, `knocked_out`. Distinct silhouette and colour accent per variant so players can tell them apart at 15 m.

**Output paths:** `game/assets/models/guards/<variant>.glb` x5, `guards_anims.glb`, `tools/blender/make_guards.py`, `game/assets/models/guards/preview.png` (all 5 side by side).

**Acceptance checklist**
- [ ] 5 files, clips on all, 5 variants distinguishable in the preview at thumbnail size.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/011-guard-variants`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/011.md` written (under 15 lines, with the PR number).
