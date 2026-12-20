Status: IN PROGRESS (codex)

# 024: Second-opinion review: Level 1 flow and pacing

**Role:** you are a level designer who has shipped co-op heist levels. Review Level 1 ("Opening Night") as written, without touching code.

**Read first:** `docs/CLAUDE_STATUS.md`, `docs/levels/level_01_opening_night.md` and `.json`, `docs/design/reviews/LEVEL_01_REVIEW.md` (do not repeat its findings; agree or disagree with them by number), `docs/design/LEVEL_01_MOMENTS.md`, `docs/design/LEVEL_01_EXPERIENCE_FLOW.md`, `docs/design/FUN_AND_DIFFICULTY.md`.

**Write** `docs/reviews/gpt_review_level01.md` (under 200 lines):
1. A beat-by-beat pacing graph in text (minute, beat, tension 1 to 5) for a 4-player run and a solo run.
2. The 5 most likely points where a first-time team gets lost, stuck or bored, each with the cause and a concrete fix.
3. Co-op check: for each room, is each of the four players doing something different? Name rooms where somebody just waits.
4. Stealth fairness: any place a guard can catch a player without a readable warning.
5. Ranked change list (at most 10): what, where, why, effort (S, M, L), risk. Mark each AGREES with LEVEL_01_REVIEW item N, DISAGREES, or NEW.

**Rules:** only write that file (create `docs/reviews/` if missing). Do not edit `game/` or the level JSON. Say "cannot tell from the docs" instead of guessing.

**Done when:** the file exists with all five parts, and `gpt-tasks/done/024.md` (under 10 lines) lists what you could not judge. Open a PR into `claude/project-thread-ruot4w`.
