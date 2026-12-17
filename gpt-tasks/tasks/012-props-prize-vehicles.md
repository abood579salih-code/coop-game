Status: IN PROGRESS (codex)

# 012: Key props: snow globe prize, canisters, van, ice-cream truck, display cases

**Goal:** Hero props for Level 1 and the getaway. Look at `docs/levels/level_01_*.md` and `docs/levels/level_01_opening_night.json` for sizes and uses.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Format: glTF binary `.glb`, Y-up, 1 unit = 1 m, origin at feet/base, facing -Z, Godot 4.8 compatible, one material (vertex colors or one 256x256 or 512x512 palette texture), no embedded 2K+ textures. Also commit the generating script under `tools/blender/` and a `preview.png` (1024x1024 turntable-free single beauty shot). Never touch other files under `game/`. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** Props: `snow_globe_prize` (heavy 2-person carry, handles, big and shiny, 1,500 tris), `power_canister` (x6 colour variants, 500 tris each), `getaway_van` (3,000 tris), `ice_cream_truck` (3,500 tris), `display_case` (open and shattered variants, 800 tris). Name any carry handles or interaction points with empty nodes `Grip_L`, `Grip_R`, `Seat_0..3`, `Door`.

**Output paths:** `game/assets/models/props/<name>.glb` each, `tools/blender/make_props.py`, `game/assets/models/props/preview.png`.

**Acceptance checklist**
- [ ] All props open in Godot with named anchor empties, each under its tri budget, one palette material shared.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/012-props-prize-vehicles`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/012.md` written (under 15 lines, with the PR number).
