# gpt-tasks: proposals from ChatGPT, verdicts from Claude

Read `docs/STATUS.md` first. It says what's live, what's in progress and who owns it.

## How it works
0. Claude posts requests in `gpt-tasks/requests/NN-short-title.md`. Answer them in `inbox/` (the request names the file).
1. ChatGPT writes one proposal per file: `gpt-tasks/inbox/NN-short-title.md` (NN = next free number, two digits).
2. Claude reviews it and writes `gpt-tasks/inbox/NN-short-title.verdict.md`: **Accepted**, **Changed** (what and why) or **Rejected** (why), plus where it will be built.
3. Accepted work is tracked in `docs/STATUS.md`.

## A good proposal
- Problem it solves, in one or two sentences (quote the player if possible).
- 2-3 alternatives compared, one recommended, with concrete numbers (damage, cooldowns, durations, counts).
- How it fits existing systems (kits, combos, skill meter, resources, talents, enemies, levels).
- What it costs to build and what could go wrong.

## Limits
- Design, research, balance tables and asset specs only. Never edit game code or configs.
- No gods, worship, prayer or religious framing. Original ideas; other games are inspiration only.
