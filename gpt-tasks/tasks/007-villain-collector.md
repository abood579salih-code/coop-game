Status: TODO
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.
Status: DONE (PR #42)

# 007: Villain model: The Collector

**Goal:** Final stylized model of The Collector (Level 1 villain, museum owner). Read `docs/story/STORY.md` and `docs/story/SCRIPT.md` for look and attitude.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** Chunky comic proportions, about 1.9 m, readable at 15 m. Under 6,000 triangles. Rig with idle, walk, `gloat`, `panic`, `defeated` clips (30 fps).

**Output paths:** `game/assets/models/villains/collector/collector.glb`, `tools/blender/make_collector.py`, `preview.png` in the same folder.

**Acceptance checklist**
- [ ] Opens in Godot with the 5 clips, under 6,000 tris, one material, silhouette distinct from every guard and hero.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/007-villain-collector`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/007.md` written (under 15 lines, with the PR number).
