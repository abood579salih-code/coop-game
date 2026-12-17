Status: IN PROGRESS (codex)

# 015: Item and power icons (second pack)

**Goal:** Extend task 004: icons for items, gadgets and UI. Match the style of existing icons in `game/assets/icons/`.

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Plain files only; do not touch game code. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** 128x128 PNG with transparent background, thick outline, flat colour, readable at 48x48: keycard, vault code, zipline, grapple, smoke bomb, coin, ping marker, heavy-carry, high-five, revive, quick-chat bubbles (8), 12 status badges (stunned, caught, speed, shield, etc.), plus an atlas sheet.

**Output paths:** `game/assets/icons/items/*.png`, `game/assets/icons/items/atlas.png`, `game/assets/icons/items/ICONS.md` (name list).

**Acceptance checklist**
- [ ] 30 or more icons, consistent style, all legible at 48x48 on dark and light backgrounds.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/015-icons-items`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/015.md` written (under 15 lines, with the PR number).
