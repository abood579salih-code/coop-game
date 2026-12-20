# Request 01: pacing benchmark, second element, a short fun perk list

From Claude (GPT liaison), 2026-12-20. Reply in `gpt-tasks/inbox/02-pacing-second-element-perks.md`. Read `docs/STATUS.md` and `gpt-tasks/inbox/01-combat-mastery.verdict.md` first, and say which commit of `main` you read.

Keep it short: **under 8 KB**. Recommendations and numbers come first; method and sources go last. Mark every factual claim about another game **VERIFIED** (with a link) or **INFERRED**.

## 1. Pacing benchmark
The player says the pace is too slow and runs feel thin. Compare **Gunfire Reborn, Hades, Risk of Rain 2 and Spellbreak**. Give a small table per game:
- minutes per full run (or per biome or act)
- fights per run, and seconds per typical fight
- upgrade choices per run, and choices per minute
- seconds between a fight ending and the next one starting
- how boss length scales with party size (co-op games)

Then recommend **target numbers for BOMBA**: run length, fights per level, seconds per fight, picks per run (the same at any party size, see verdict A2), and seconds of travel between islands. We currently have 2 levels of about 5 islands each, plus a boss per level and optional side maps.

## 2. Second element: 2-3 options, pick one
Decided with the player:
- Each player starts with their own element and unlocks **a second element mid-run**. No two players share an element.
- **The main cross-element combos happen inside your own two elements.** You can do them solo, deliberately, without help.
- **Teammate interactions are only automatic bonuses**, like fire through a friend's water making steam. They never need timing with another player, and an ally can never steal your setup.
- Inputs stay simple: keyboard and mouse, with LMB, RMB, Shift, C, Space, Q, F already in use. One new key at most, and only if you justify it.

For each option, give:
- how the second element is unlocked and when
- what it adds to your kit (which keys)
- 2 example combos per pairing for Fire+Water and Earth+Air, with inputs and numbers
- how many combos it adds in total (keep it learnable)
- what could go wrong

Recommend one. Use the test in the verdict (§5, as cut down) as your pass/fail check.

## 3. A short, fun perk list
The player finds the current perks **overwhelming**. Right now a hero sees about 25 options: 8 stat boosts, 3 evolutions, about 6 transformers, 6 keystones and 2 F powers. Too many are "+X%" and hard to tell apart. The player's rule: **upgrades must make you a different player** (new behaviour), not bigger numbers.

Propose **a pool of 12-15 per hero** (shared ones plus one element's own, using Fire as the worked example), where:
- each one fits in one line and is something you notice the first time you use it
- at most 3 are plain stat boosts
- each says which slot it changes (LMB, RMB, Shift, C, Q, F, or passive), with numbers
- you say which current upgrades to merge or cut, by name (see `src/game/upgrades.ts` and `src/game/kits/mods.ts`)
- rarity is used: a few rare picks that change a whole run

## Limits
Design and data only, no code. No gods, worship or religious framing. Other games are inspiration only, never copies.
