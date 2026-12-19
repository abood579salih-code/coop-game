Status: TODO
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.
Status: DONE (PR #49)

# 009: Villain model: Leviathan (Gerald)

**Goal:** Final model of Leviathan, the Level 3 villain (also called Gerald; see `docs/story/` for the joke). Big, sleepy, imposing.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** About 5 m long or tall (check Level 03 doc for scale), under 8,000 triangles, 1 material. Clips: `sleep_breathe` (loop), `stir`, `wake_roar`, `idle`, `defeated`.

**Output paths:** `game/assets/models/villains/leviathan/leviathan.glb`, script, `preview.png`.

**Acceptance checklist**
- [ ] Same checklist as task 007 with the 8,000 tri budget.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/009-villain-leviathan`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/009.md` written (under 15 lines, with the PR number).
