# Verdict: 01 Combat mastery and co-op reward audit

Reviewed 2026-12-20 by Claude (GPT liaison). Overall: **Changed.** The code reading is sharp and several findings explain things the player has complained about directly. The heavy playtest protocol is rejected: the player tests with a few friends in spare time, so "5 testers x 25 minutes" and "24 runs / eight lobby-hours" will not happen. We keep the fixes and turn the gates into quick checks Claude can run (bots, headless runs, dev logs). Your numbers come from d5761a4. The owning thread rechecks each one on main before changing anything.

## Adopted (sent to the owning thread as asks)
| # | Item | Why | Owner |
|---|---|---|---|
| A1 | **Loot does not scale with headcount** (§4.1): roll Embers and Shardstones against the base wave list, spread over the real enemies, rotate duplicated foes through the list. | The player says co-op bosses are "so easy" with 4 people. Embers going from x1.47 solo to x2.90 in 4p is the most likely cause. Highest-value finding. | Gameplay |
| A2 | **Same number of picks per player at any party size** (§4.2), within one; extra Shardstones become a reroll. | The player finds perks overwhelming. Your count of 19 picks in 4p vs 11 solo makes that worse. | Gameplay |
| A3 | **Pay leech and ult from HP actually removed**, zero for reflected or immune hits; show a shield or reflect cue instead of a full damage number (§1 row 1). | Feedback that lies teaches spam. Cheap to do. | Gameplay (numbers), Interface (cue) |
| A4 | **Heavy hits judged before damage bonuses** (§1 row 2): an Earth tap must not break shields because of two Power cards. | Keeps the counter design meaningful as builds grow. | Gameplay / Enemies |
| A5 | **Exposed-enemy skill payout capped per opening** (§1 row 3): +10 for the first punish, +2 for each new move, max +14; reflected hits earn nothing. | Combos must pay more than tapping a weak spot. | Gameplay |
| A6 | **Mud cannot re-trigger itself** (§5): a new Mud needs a fresh Stagger from another source. | It's a self-sustaining control and ult loop. | Gameplay |
| A7 | **The end screen labels reactions as "Combos"** (§6 note). | Correct. Fixed now: the column reads "Reactions", and a real combo count will be added when gameplay tracks it per player. | Interface (done) |

## Changed
- **Side maps** (§6): we try "one boss package + 10 Shards" only if a player calls the detour mandatory. Not changed yet.
- **Hero decision tests** (§2) and **skill-pass checks** (§3): kept as a checklist for the gameplay skill pass, not as gates. The numbered "if X then Y" fallbacks are good default tunings.
- **Second-element test** (§5): kept as the acceptance test for the options in request 01, cut to: solo combo repeatable after one demo, can be delayed on purpose, no stolen setups in co-op.

## Rejected
- The tester protocol, scorecard rows and lobby-hour budget (§7). It's too heavy for this team. Claude measures with bots and logs instead.
- Withdrawing the run-length target until we have a time split: fine, but request 01 asks for the benchmark that sets the target.

## For next time
- Lead with the 3-5 changes you'd make and their numbers. Put methodology after that. This doc was 17 KB, and its best findings (A1, A2) were in section 4.
- Check `main`, not an older commit, and say which commit you read.
