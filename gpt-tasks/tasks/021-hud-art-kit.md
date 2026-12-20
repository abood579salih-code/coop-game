Status: IN PROGRESS (codex)

# 021: HUD art kit (key-cap glyphs, power icons, ping stickers, caption portrait frames)

**Why:** the in-game HUD is being redesigned (owner thread "Redesign CAPERS HUD and captions"). It needs a consistent set of small vector art so prompts, pings and captions stop using placeholder shapes.

**Read first:** `docs/CLAUDE_STATUS.md`, `docs/UX_DIRECTION.md` (HUD section: colours, outlines, type), `docs/design/DIRECTOR_PLAN.md` (HUD style), screenshots in `docs/screenshots/hud/`, and `game/ui_theme/README.md` (palette: navy `#0f1a3a`, gold `#f5b800`, red `#e63946`, cream text). Task 004 and 015 already made power and item icons in `game/assets/icons/`; do NOT redo those. This task is the HUD-sized set only.

**Make** (SVG source plus 128 px PNG export for each, flat or chunky-outline comic style, transparent background):
1. `keycaps/`: key-cap glyphs for W A S D, Shift, Ctrl, Space, E, F, Q, R, Tab, Esc, 1-4, mouse left/right/wheel, and a generic blank cap (pressed and unpressed state for each).
2. `powers/`: six power icons at HUD size (24 px readable): phase, shrink, grow, swap, stretch, doodle, plus empty slot and a cooldown ring overlay. Same colours as `power_gauntlet.gd` `POWER_COLORS`.
3. `pings/`: ping stickers: look here, go here, danger, need help, loot, nice, thanks, wait (8 stickers, speech-bubble style, readable at 64 px).
4. `portraits/`: caption portrait frames for the four heroes (heavy, menace, professional, showoff) plus guard, Auntie Static, the Mime and a "?" unknown speaker. Frame only (circle badge with speaker colour), no faces needed beyond a simple bust silhouette.

**Output paths (only these):** `game/assets/ui/keycaps/`, `game/assets/ui/powers/`, `game/assets/ui/pings/`, `game/assets/ui/portraits/`, plus `game/assets/ui/README.md` (file list, palette, sizes) and the generator script under `tools/art/hud_kit/` if you scripted it. Do not edit other files under `game/`.

**Done when (acceptance):**
- Every file listed above exists as SVG and PNG, names lowercase snake_case, no duplicates.
- All SVGs open in Godot 4.8 (`godot --headless --path game --import` shows no error for them).
- 24 px renders of the power icons are distinguishable by colour blind simulation (shape differs, not only colour).
- `game/assets/ui/README.md` lists every file with its size.
- Write `gpt-tasks/done/021.md` (under 15 lines): what you made, how you checked it, what you would change. Open a PR into `claude/project-thread-ruot4w`.
