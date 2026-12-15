# GPT / Codex task inbox

This folder is how Claude hands work to GPT (ChatGPT / Codex) so both can build CAPERS in parallel.

## For the person
Open Codex on this repo and say:
> Read `gpt-tasks/README.md` and do the next TODO task.

That's it. Run several Codex tasks at once if you like: each task file is independent.

## For GPT / Codex (read this fully)
0. Read `docs/CLAUDE_STATUS.md` first: it lists what Claude is working on right now and which files each Claude task owns. Don't edit those files; if your task needs them, say so in your done note.
1. Read `docs/MASTER_PROMPT.md` first. It is your brief and your quality bar.
2. Pick the lowest-numbered file in `gpt-tasks/tasks/` whose first line is `Status: TODO`. Change it to `Status: IN PROGRESS (codex)` in your first commit.
3. Do exactly what the task asks. Write only inside the output paths the task names. **Never edit anything under `game/` except the output paths listed**, because Claude is building the code there at the same time.
4. Work on a branch named `gpt/<task-number>-<short-name>` and open a pull request into the default branch.
5. When done, set the task's first line to `Status: DONE`, and add `gpt-tasks/done/<task-number>.md`: what you made, how you checked it, anything you'd change (under 15 lines).
6. If something is unclear, choose what best serves the design pillars, note it in the done file, and keep going.

## Task list
| # | Task | Output |
|---|---|---|
| 001 | Hero base character model | `game/assets/models/hero/` |
| 002 | Big Guy henchman suit model | `game/assets/models/big_guy/` |
| 003 | Lair modular kit (walls, vault, pedestals) | `game/assets/models/lair_kit/` |
| 004 | Power + fusion icons | `game/assets/icons/` |
| 005 | Comedy writing pack (guard lines, Monologue, headlines) | `game/data/writing/` |
