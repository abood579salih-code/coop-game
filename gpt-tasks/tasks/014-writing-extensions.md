Status: IN PROGRESS (codex)

# 014: Comedy writing pack extensions

**Goal:** Extend task 005's writing pack. Read what exists in `game/data/writing/` and `docs/story/` first and match the voice (family-friendly, punchy, nostalgic).

Read first: `docs/MASTER_PROMPT.md`, `docs/CLAUDE_STATUS.md`, `docs/design/VISION.md` (if present), `docs/GRAPHICS.md`, `docs/crew/README.md`.

**Technical rules (all model tasks):** Plain files only; do not touch game code. Budget target: whole game 100 FPS on an RTX 4060 laptop, so stay under the triangle counts below.

**Spec:** Add JSON files in the same schema as existing ones: 60 more guard barks (idle, alert, search, lose-track, caught-player) split by guard variant, 40 intercom lines for Level 1, 30 for Level 2, 30 for Level 3, 20 loading-screen tips, 15 fake newspaper headlines for the win and 15 for the loss. No line over 90 characters. No repeats of existing lines.

**Output paths:** `game/data/writing/barks_extra.json`, `intercom_levels.json`, `tips.json`, `headlines_extra.json`, plus `game/data/writing/README.md` section describing schema (append only).

**Acceptance checklist**
- [ ] Valid JSON, counts met, spot-check 10 lines for tone and uniqueness.
- [ ] Only the output paths above were changed.
- [ ] Branch `gpt/014-writing-extensions`, draft PR into `claude/project-thread-ruot4w`.
- [ ] `Status: DONE` set, and `gpt-tasks/done/014.md` written (under 15 lines, with the PR number).
