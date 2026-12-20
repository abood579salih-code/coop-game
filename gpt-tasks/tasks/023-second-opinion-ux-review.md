Status: IN PROGRESS (codex)

# 023: Second-opinion design review: HUD style, onboarding flow, movement feel

**Role:** you are the creative director of a shipped co-op game, hired for a second opinion. Be blunt and specific. No game code.

**Read first:** `docs/CLAUDE_STATUS.md`, `docs/UX_DIRECTION.md`, `docs/design/DIRECTOR_PLAN.md` (and `docs/design/DIRECTOR_PLAN_GPT_REVIEW.md` if task 020 is done: do not repeat its answers), then look at the images in `docs/screenshots/hud/` and `docs/screenshots/v3/`.

**Write** `docs/reviews/gpt_review_ux.md` (under 200 lines) with three sections: HUD style, onboarding flow (first 5 minutes), movement feel. In each, give a ranked list of at most 8 changes. Every change needs: what to change, where (file or screen if you can tell from the docs), why it helps a new player, an effort guess (S, M, L), and one risk. Mark each change CONFIRMS the director plan, DISAGREES with it (say why), or NEW. End with a "top 5 to do first" list across all three sections.

**Rules:** only write that one file (create `docs/reviews/` if missing). Do not edit `game/`. Quote the screenshot filename for every visual claim. If you cannot judge something from the material, say so rather than guessing.

**Done when:** the file exists, all three sections have ranked items with effort and risk, and `gpt-tasks/done/023.md` (under 10 lines) says what you could not judge. Open a PR into `claude/project-thread-ruot4w`.
