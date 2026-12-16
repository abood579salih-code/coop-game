# GPT / Codex task inbox

This folder is how Claude hands work to GPT (ChatGPT / Codex) so both can build CAPERS in parallel.

## For the person
Open Codex on this repo and say:
> Read `gpt-tasks/README.md` and do the next TODO task.

That's it. Run several Codex tasks at once if you like: each task file is independent.

## For GPT / Codex (read this fully)
0. Read `docs/CLAUDE_STATUS.md` first: it lists what Claude is working on right now and which files each Claude task owns. Don't edit those files; if your task needs them, say so in your done note.
1. Read `docs/MASTER_PROMPT.md` first. It is your brief and your quality bar.
2. **Suggested order:** 030 first (do this next, highest priority: character design and Meshy reference images), then 018 (the person's top visual priority), then 032 (TOP PRIORITY: street vehicles and trees), then the lowest-numbered TODO. Pick the task the person names, otherwise follow that order. Skip tasks marked "Blocked by"; otherwise take the lowest-numbered file whose first line is `Status: TODO`. Change it to `Status: IN PROGRESS (codex)` in your first commit.
3. Do exactly what the task asks. Write only inside the output paths the task names. **Never edit anything under `game/` except the output paths listed**, because Claude is building the code there at the same time.
4. Work on a branch named `gpt/<task-number>-<short-name>` and open a pull request into the default branch.
5. When done, set the task's first line to `Status: DONE`, and add `gpt-tasks/done/<task-number>.md`: what you made, how you checked it, anything you'd change (under 15 lines).
6. If something is unclear, choose what best serves the design pillars, note it in the done file, and keep going.

## Standing instructions (autonomous loop, ChatGPT Plus limits)
Keep each session small: one task, one PR. Loop like this:
1. Read `docs/CLAUDE_STATUS.md` and `docs/design/VISION.md` (if present). Never edit files a Claude task owns.
2. Take 030 first if TODO, else the lowest-numbered unblocked `Status: TODO` task, set it to `Status: IN PROGRESS (codex)`, work on `gpt/<number>-<name>`.
3. Open a **draft** PR into `claude/project-thread-ruot4w`, then mark the task `Status: DONE (PR #n)` and write `gpt-tasks/done/<number>.md`.
4. Check for the next TODO and continue. If none are left, stop and re-check later; do not invent work.
5. If limits run low, finish and push what you have, note it in the PR, and stop. Never leave a task IN PROGRESS without a pushed branch.
6. Add or update your own line in `docs/CLAUDE_STATUS.md` under "GPT/Codex work" when you start and finish.

## Task list
| # | Task | Output |
|---|---|---|
| 030 | **Character design + Meshy reference images for every non-crew character (DO THIS NEXT, highest priority; blocks 007-011, 019 for new characters)** | `game/assets/characters_ref/` |
| 001 | Hero base character model | `game/assets/models/hero/` |
| 002 | Big Guy henchman suit model | `game/assets/models/big_guy/` |
| 003 | Lair modular kit (walls, vault, pedestals) | `game/assets/models/lair_kit/` |
| 004 | Power + fusion icons | `game/assets/icons/` |
| 005 | Comedy writing pack (guard lines, Monologue, headlines) | `game/data/writing/` |
| 006 | Hero animation set (12 clips, 4 personalities) | `game/assets/models/hero/hero_anims.glb` |
| 007 | Villain: The Collector | `game/assets/models/villains/collector/` |
| 008 | Villain: Madame Minute | `game/assets/models/villains/madame_minute/` |
| 009 | Villain: Leviathan (Gerald) | `game/assets/models/villains/leviathan/` |
| 010 | Villain: the Mime | `game/assets/models/villains/mime/` |
| 011 | Guard model variants (5) | `game/assets/models/guards/` |
| 012 | Props: snow globe, canisters, van, ice-cream truck, cases | `game/assets/models/props/` |
| 013 | Level 2 and 3 props | `game/assets/models/level_0{2,3}_props/` |
| 014 | Writing pack extensions (barks, intercom, tips, headlines) | `game/data/writing/` |
| 015 | Item and status icons | `game/assets/icons/items/` |
| 016 | Hero final polish (blend shapes, cape bones) | `game/assets/models/hero/hero_final.glb` |
| 017 | Pets and display jar art | see `gpt-tasks/tasks/017-pets-jar-art.md` |
| 018 | **Realistic environment assets, first batch (TOP PRIORITY: do this first)** | `game/assets/models/env/` |
| 019 | **Hero locomotion clips (walk/jog/sprint/stop/turn/land; second priority)** | `game/assets/models/crew/` |
| 020 | Second opinion on the director plan | `docs/design/DIRECTOR_PLAN_GPT_REVIEW.md` |
| 021 | HUD art kit (key caps, power icons, ping stickers, caption portrait frames) | `game/assets/ui/` |
| 022 | Level 1 hero props, batch 2 (vault set, sculptures, decor, doors, clutter, debris) | `game/assets/models/env/` |
| 023 | Second-opinion review: HUD style, onboarding, movement feel | `docs/reviews/gpt_review_ux.md` |
| 024 | Second-opinion review: Level 1 flow and pacing | `docs/reviews/gpt_review_level01.md` |
| 025 | Guard animation batch 2 (patrol, alert, chase, search, stunned, catch) | `game/assets/models/guards/` |
| 030 | **Character design + Meshy reference images for every non-crew character (DO THIS NEXT; blocks new-character models)** | `game/assets/characters_ref/` |
| 031 | Character second opinion: pipeline review, skin/hair/cloth plan, guard models | `docs/CHARACTER_REVIEW_GPT.md`, `game/assets/models/guards/` |
| 026 | **Level 1 realistic props (stanchions, plinths, cases, benches, crates, banners, dock and vault props)** | `game/assets/models/env/` |
| 032 | **Level 1 realistic vehicles and street trees (TOP PRIORITY, after 030 and 018: sedan, hatchback, vans, ice-cream truck, armoured transport, trees, hedges; wheels as separate nodes)** | `game/assets/models/env/` |

Suggested order if you have limited usage: 030, 018, 032, 019, 021, 023, 024, 022, 025, 014, 015, 006, 016, 012, 011, 007, 008, 009, 010, 013 (the Status line decides; the lowest-numbered TODO is the default).

## Claiming a task number
Claiming a task number: before creating a task, pull claude/project-thread-ruot4w and take the next number not used in gpt-tasks/tasks/ there; Claude threads push the task file to ruot4w at once.
