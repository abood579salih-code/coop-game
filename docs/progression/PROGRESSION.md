# CAPERS: Progression design

Data lives in `docs/progression/data/*.json` (all `version: 1`, snake_case ids, loadable with `JSON.parse_string`). This doc explains the intent; the JSON holds the numbers. Numbers are a first pass for playtest tuning.

## Loop at a glance
**Campaign ("Season") = 5 runs**, one villain each: Collector, Gardener, Count Mirror, Madame Minute, Leviathan. Beating all five without a full wipe on the last run unlocks a secret 6th: The Mime. Each beaten villain returns with a counter-upgrade (`run_structure.json`).
**Run (35 to 45 min)** = Ride In (6-8) → Caper (20-25, 2-3 floors, Phone Booth between floors) → Getaway (5-7).
Pillar link: *what you do on the way in decides how you get out*. Street Heroics raise City Opinion (civilians help in the getaway), planted escapes pay off, and greedy loot slows you down.

## Four currencies
| Currency | Lives | Earned by | Spent on |
|---|---|---|---|
| Cash | one run | loot, banked on escape | score only |
| Juice | one run | Street Heroics, side jobs, objectives | power levels and perks in the Phone Booth |
| Fame | forever | run score → rank (S/A/B/C/D) | HQ tree (`meta_hq.json`) |
| Heat | per run, 0-10 | chosen up front plus curses | raises Fame payout, adds difficulty |

Wipe rule (`run_structure.json`): lose cash, loot and held powers; keep 50% of Juice, 25% of normal Fame (min 30, the "Participation Trophy"), all unlocks, HQ and discovered fusions/traits. The first 2 wipes per campaign don't consume a run. If at least one hero extracts, it counts as a success and the lost heroes become next run's Package. Failing never costs meta progress.

## Powers and upgrades (`powers_upgrades.json`)
- Each hero: 1 innate trait + 2 stolen-power slots, reset every run (roguelite part).
- Each power has 3 levels (L2 = 40 Juice, L3 = 90 Juice). L2/L3 change *behavior* and quirk flavor, not just numbers. At L3 pick branch A or B.
- Every power has a **cursed variant** (stronger, funnier drawback) offered at the Phone Booth.
- `synergy_tags` drive perk offers and hint which fusions are near.

## Modifiers (`modifiers.json`)
- **Perks:** at each Phone Booth every player picks 1 of 3 (common/rare/legendary). Build identity inside a run.
- **Curses:** optional before the run, add Heat and a Fame bonus %.
- **Villain traits:** 6 rolled per run, discovered with the finding tools (informant reveals one free). Detection stays quick.

## Fusions (`fusions.json`)
40 fusions in 4 tiers (12/12/10/6). Discovered by high-five (DECISIONS #8), or unlocked via HQ blueprint, rescue reward or villain drop. Each has a quiet and a loud use plus a funny side-effect quirk. Using a fusion toward objectives builds **mastery** (3 levels: 3/8/20 objectives) for cosmetics and small perks. Unknown combos fall over funny (`fail_combos`); the Fusion Lab can hint at near-misses.

## Economy (`economy.json`)
22 loot items, each with cash and kg. Weight slows you in the Getaway ("drop the gold or leave the scientist?"). Score = cash + style bonuses (stealth, no alarm, teamwork, fusions) − penalties. Rank thresholds: D 80, C 180, B 320, A 520, S 800 Fame base. Target: about 260 Fame for an average run, 430 for a good one, 620 for a great one.

## Meta progression (`meta_hq.json`)
HQ under a laundromat, 40 nodes, about 33,000 Fame total. Branches: Heromobile (8), Roster heroes (6, rescued via Last Stand and rescue missions), Gadget Wall (8), Informant and Prep (8), Rogues Gallery (6), Fusion Lab (4). First meaningful unlock after run 1 (60-150 Fame); full tree in roughly 50-60 runs. Meta gives **sideways options and fun, not raw power**, so a friend on run 1 still plays the same game as one on run 100.

## Difficulty scaling (`difficulty.json`)
- **Player count:** p1..p4 tables for guard count, vision, alarm decay, villain ETA, collapse timer, loot value, revive time, Juice. Solo gets a dumb sidekick drone that carries loot and revives once (it never uses powers); p2 optional.
- **Heat 0-10:** each level adds an effect and Fame; gated by clearing the previous level.
- **Adaptive assist:** after 2 failed runs in a row, gently eases (never announced as easy mode).

## Implementation notes for code
- Load JSON into plain Dictionaries at startup; no code path per power or perk, only per `effect`/`params` key handled by behaviors.
- Host owns all currencies and rolls; clients display.
- The code must define `rescued_<hero>` flags referenced by HQ requirements.
- Open for the person: heat gating, Fame curve and perk strength are guesses; tune after the first 4-player playtest.
