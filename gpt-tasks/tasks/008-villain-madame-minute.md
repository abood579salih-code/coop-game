Status: TODO
Blocked by 030 (design refs first): use the Meshy GLB from the person if it exists; see 030 Follow-up.
Status: DONE (PR #46)

# 008: Villain model: Madame Minute

**Goal:** Final model of Madame Minute (Level 2 villain, time-obsessed). Check `docs/story/STORY.md` and `docs/levels/` Level 02 for look.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** About 1.8 m, under 6,000 triangles, clock motifs (kept as geometry, not textures). Clips: `idle`, `walk`, `gloat`, `check_watch`, `defeated`.

**Output paths:** `game/assets/models/villains/madame_minute/madame_minute.glb`, script, `preview.png`.

**Acceptance checklist**
- [ ] Same checklist as task 007.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/008-villain-madame-minute`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/008.md` written (under 15 lines, with the PR number).
