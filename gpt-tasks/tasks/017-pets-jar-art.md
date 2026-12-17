Status: IN PROGRESS (codex)

# 017: Villain pets and display jar models

**Goal:** Replace the primitive stand-ins in `game/jar/` with charming low-poly models. Read `game/jar/README.md` (section on GPT art needs) first; each model drops into its `model_path` slot in `game/jar/pets.json`.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md`, `docs/GRAPHICS.md`.

**Technical rules (all model tasks):** glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture). Commit the generating script under `tools/blender/` and a `preview.png`. Never touch other files under `game/`.

**Models (each under 2,500 tris, with a simple walk/idle):**
1. Collector's cat (fat, vain, tiny gold collar).
2. Goldfish in a bowl on wheels (water surface visible, wobbles when moving).
3. Robot vacuum with googly eyes and a bumper.
4. Display jar: glass cylinder on a plinth with a brass plaque reading SLIGHT WEAR, plus a cracked variant and a shattered-pieces variant.

**Output paths:** `game/assets/models/pets/` (`cat.glb`, `goldfish_bowl.glb`, `vacuum.glb`, `jar.glb`, `jar_cracked.glb`, `jar_shattered.glb`, `preview.png`), `tools/blender/make_pets.py`.

**Acceptance checklist**
- [ ] Walk and idle animations on the three pets, tris under budget.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/017-pets-jar`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/017.md` written (under 15 lines, with the PR number).
