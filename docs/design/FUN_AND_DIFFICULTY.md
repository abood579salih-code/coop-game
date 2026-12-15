# Fun and difficulty: Level 01 "Opening Night"

Written 2026-12-15 as a design-director review of the level 01 design (`docs/levels/level_01_opening_night.*`), the build on `claude/project-thread-ruot4w`, `docs/progression/` and `docs/DECISIONS.md`. It sets the targets the level is tuned toward, says what is wrong today, and lists the changes. Numbers are first guesses: the playtest bots and the first real 4-player session replace them.

## 1. The verdict in one paragraph

The level design is strong: one readable loop (plant, enter, collect powers, split knowledge, grab, escape), every power gets a moment, the comedy is planned into the space. **The build is not yet a game, because nothing can go wrong.** Getting caught is a 10 s nap where you fell. The only way to lose is the 90 s collapse, and the prize carrier sprints at full speed, so the "long way" without a plant takes about 20 to 25 s instead of the designed 70 s. That makes planting optional, the getaway tension-free, and the whole caper a walk. Ideas are good; stakes are missing. Fix stakes first, polish second.

## 2. What the build actually does today (checked in code)

| Area | Today | Problem |
|---|---|---|
| Spotted | Suspicion fills in about 0.6 s at point-blank, 0.45 s "!" beat, then chase at 6.6 m/s. Alarm +1. | Fine shape. Detection is a touch snappy for players who just learned the cone. |
| Caught | `knock_out()` for 10 s in place, then auto-revive. Teammate revive is instant. Alarm goes to 2. | No cost. No funny cell rescue. Nobody fears guards. |
| Alarm | Drops one level every 20 s idle. Lockdown (shutters, public vault code) is not built. | Going loud has no downside and no upside. "Ghost" means nothing. |
| Lose condition | Only the collapse timer. A team that is all knocked out still has the clock. | No second way to fail, so the caper (12+ min) has no tension at all. |
| Prize weight | `carry_speed_mult 0.6` is in the JSON but never applied. One hero carries it at full sprint. | The getaway needs no teamwork. The long way is trivially fast. |
| Long way exit | `Exit_long_way` sits at the east end of the street, right outside the gift shop. | About 130 m from the vault. Sprint 9 m/s = ~15 s of running. Planting is pointless. |
| Guards in getaway | All non-chasing guards walk to the vault. | They arrive after the heroes left. The getaway has no opposition. |
| Telemetry | `Log.event` lines only with `--test-log`. No run summary, no results screen stats. | Can't measure any target below. |

**Measured by the playtest bots (2026-12-15, commit efd178c, guards off, bots sprint the navmesh):**
| Run | Result | Target |
|---|---|---|
| Long way, no plant, 1 carrier | prize grab to extracted **16.0 s** | about 70 s |
| Car planted, 4 bots | lair entry to extracted 53.7 s, carry 11.6 s, **78.7 s of 90 left** | 20 to 40 s left |
| Same run | max alarm 0, 3 laser KOs (none raised the alarm), 0 spotted | lasers walked through should raise alarm +1 (design) |

**Guards on** (4 route bots that ignore stealth): two runs both won by car, 80 to 82 s lair to extract, **56 to 68 s of collapse left**, max alarm 2, 12 spotted and 8 to 9 caught per run. Random explorers over 2 min: 25 to 38 caught, never lost. Full table: `docs/qa/LEVEL_01_PLAYTEST.md` (PR #28). This confirms it: a team that plays badly on purpose still wins easily, so the BUSTED rule, holding cells and the heavy prize (5b items 1 to 3) are required before any number tuning matters.

Two holes the bots found: the carrier **jumps over the closed lobby turnstile**, and the **front door shutter never drops** at collapse start, so the "long way" goes straight out the front door. Even the planted route is far too easy: the heavy prize (5b item 1) and the collapse hazards must bite on every route, not only the long way.

## 3. Targets

These are what "fun and challenging" means for this level in numbers. Measure them with the run summary in section 6.

**Run shape**
| Metric | Target |
|---|---|
| First clear, new 4-player group | 12 to 16 min, 2 to 3 attempts |
| Repeat clear, same group | 7 to 10 min |
| Attempt that fails | ends within 1 to 6 min of the mistake (fail fast, not after 15 min of nothing) |
| Fail to playing again | under 15 s (instant retry, same seed offered) |
| Longest stretch with no decision or threat | under 60 s |

**Success rates (4 players)**
| Situation | Target |
|---|---|
| New group, first attempt | 35 to 50% win |
| New group, by 3rd attempt | 75%+ |
| Experienced group | 90%+, with medals as the real challenge |
| Planted escape, 2 carriers | finish with 20 to 40 s left on the 90 s collapse |
| Long way (no plant), 2 carriers, clean | finish with 0 to 15 s left; about 40% succeed |
| Long way, 1 carrier | almost always fails (that's the lesson) |

**Stealth**
| Metric | Target |
|---|---|
| Point-blank detect (moving, in cone) | about 0.8 s, then 0.6 s "!" (enough to react, too short to undo) |
| Spotted events per new-group run | 3 to 6 |
| Catches per new-group run | 1 to 3, all rescued in under 30 s |
| Runs that reach alarm 1 | about 60% |
| Runs that reach lockdown | about 25% |
| "Ghost" (alarm 0 all run) | under 10% of new runs; a medal people chase |

**Tension and release.** The run should breathe in this order: calm street (planning, jokes) → tense entry → release (first powers) → tense gallery timing → big release (first fusion, Pocket Rocket) → hardest stealth beat (split-knowledge vault) → release (powers in the vault, grab) → peak tension (90 s getaway) → payoff (newspaper). Each tense stretch is under 3 min; each release has a laugh or a power.

## 4. Review by pillar

**Core loop.** Good. Plant → enter → collect → crack → grab → escape is easy to explain and every step uses a power. Keep it.

**Difficulty curve.** Entry and gallery should be the easiest (guards on long loops), the atrium the first fusion check, the vault approach the hardest stealth beat, the getaway the hardest execution beat. Today the curve is flat because failure costs nothing.

**Failure and retry.** This is the biggest fix. Getting caught must hurt a bit and be funny: the guard marches you to the holding cells off the lobby (the designed beat), a teammate must go and open the bars (2 s hold). If every hero is in a cell or down at the same time, the run ends: **"BUSTED"** newspaper, the guards' line of the day, retry in under 15 s. That gives the caper its own tension separate from the collapse, and the rescue detour becomes a co-op story.

**Fairness.** Getting caught must always feel like your fault and look funny. Rules: every guard has a readable tell (sweep, sneeze, snack, stop facing the statue), a visible cone or eye line, a "?" before a "!", and the "!" beat is long enough to dive behind cover. No guard ever spawns in or sees through floors. A hero standing still in shadow fills suspicion slower than one running.

**Co-op dependence.** Already good in the caper (Big Guy, split code, fusions). Missing in the getaway: one hero can carry the prize alone at full speed. Make the prize genuinely heavy: alone you walk slowly, with two you walk, Grown you run. Now the getaway needs two carriers plus two clearers (doors, Doodle planks, swaps), which is exactly the 4-player picture.

**Skill vs chaos.** Good balance on paper: stealth timing and the code relay are skill; Swap momentum, tangles, the Centerpiece dropping through the floor are chaos. Rule to keep: chaos may cost time, never the whole run on its own. A Phase drop puts the prize on a lower floor, not out of reach.

**Clear goals and feedback.** Needs: objective line on the HUD per act ("Plant ONE escape", "Find the vault code", "GET OUT"), the collapse timer big and loud, plant state shown on the getaway HUD ("Your ride: ZIPLINE, terrace"), guard "?" and "!" icons, a cell counter ("2 heroes in the cells"), and a results screen with the run stats.

**Reasons to replay.**
1. Medals per level: Ghost (alarm 0), Full Set (all 6 powers), Nobody Left Behind (no one in cells at the end), Long Way Home (win without a plant), Under 8 Minutes.
2. Per-run variation that keeps the map readable: vault code (built), plus 2 route variants per patrolling guard picked by run seed, Monitor Mo's sit time 15 to 25 s, and which plant spot is "hot" (a guard posted near it).
3. Heat levels from `docs/progression/data/difficulty.json` once level 1 is beaten.
4. Different entries (Big Guy, dock, skylight) each with a different first 3 minutes.
5. The newspaper headline built from what happened, so every run has a story to share.

## 5. Changes

### 5a. Done in this PR (data and tuning only)

| File | Change | Why |
|---|---|---|
| `game/ai/guard_config.gd` | `detect_rate` 1.6 → 1.25 | point-blank detect ~0.8 s instead of ~0.6 s |
| `game/ai/guard_config.gd` | `still_factor` 0.7 → 0.5 | freezing in place is a real skill move |
| `game/ai/guard_config.gd` | `reaction_time` 0.45 → 0.6 | a readable, funny "!" beat and a fair chance to dive away |
| `game/ai/guard_config.gd` | `decay_rate` 0.12 → 0.18 | a near-miss calms down in ~2 s instead of ~3 s, so the "?" moment is forgiving |
| `game/levels/level_01/level_01.json` + docs copy | new `difficulty` block (carry rules, catch rules, busted rule, alarm cooldown, revive hold, getaway guard posts, long-way exit spot, medals) | single source of truth for the code changes in 5b |
| same | `escapes.long_way.brisk_time_s` 70 kept as the target, note says what makes it true | |
| `docs/progression/data/difficulty.json` | p4 vision cone 70 → 100 to match the built guards; alarm decay p4 9 → 30 s; revive 2.5 → 2 s hold; notes | docs and build disagreed |

### 5b. Code changes for the main thread (in priority order)

1. **Make the prize heavy.** Read `difficulty.carry` from the level JSON. One holder: no sprint, speed × 0.6 of walk (3.6 m/s). Two holders within 2 m who both pressed interact: walk speed, no sprint. Grown holder: full sprint. Show "TOO HEAVY! Get help" the first time.
2. **Holding cells instead of the 10 s nap.** On catch, the guard drags the hero (or teleports with a puff) to the cells `X` off the lobby. Teammate opens the bars with a 2 s hold. Lasers and falls keep the short knockout (4 s, 5 s).
3. **BUSTED lose condition.** If every hero is in a cell or knocked out at once during CAPER or GETAWAY, the run is lost. Results screen and newspaper, retry button.
4. **Move `Exit_long_way` to the west end of the street,** at the crew's arrival van past the spawn (cells x 0 to 1, rows 20 to 27; see the arrival section in `LEVEL_01_EXPERIENCE_FLOW.md`). The long way then runs the length of Gala Street past Doorman Dale, back to the van you came in. In `tools/build_level_01.gd` line ~815.
5. **Getaway guard posts.** On GETAWAY, Gary goes to lobby cell [30, 7] (by the gift shop door) and Shelly to atrium cell [22, 14] (foot of the atrium stairs) and stand alert there; the others go to the vault as now. These are on the long way only, so the planted routes stay clean and the long way is a gauntlet.
6. **Gift shop window smash.** 3 s hold to break (noise), instant for a Grown hero.
7. **Alarm cooldown 30 s and floor at 1 after a catch.** Read `difficulty.alarm_cooldown_s`. A catch means the guards know; alarm stays at least 1 for the rest of the run.
8. **Revive is a 2 s hold,** not instant.
9. **Run summary telemetry.** On WON or LOST, emit `Log.event("run_summary", {...})` and keep it for the results screen: duration, result (won / busted / collapsed), planted escape, exit used, collapse seconds left, max alarm, spotted, caught, rescued, powers collected, fusions used, carriers at exit. This is how we check section 3.
10. **Lockdown as designed** (shutters on the two atrium doors, public vault code). Lower priority: it is the "loud path" and matters once going loud has a cost.
11. **Front door shutter drops at collapse start, and the lobby turnstile cannot be jumped** (raise its collider to 2.2 m or make it a full-height gate). Both found by the bots. Lasers walked through should raise alarm +1 as designed, not only knock out.
12. **HUD objective line and medals** on the results screen (UI thread can take these).

### 5c. Later, after the first real playtest

- Guard route variants per run seed (2 per patroller).
- Per-player-count collapse (DECISIONS keeps 90 s for now): if 2-player groups fail the getaway over 60% of the time, try 105 s for p2.
- Adaptive assist (already in difficulty.json): after 2 failed runs in a row, +10 s collapse and 10% slower detection, never announced.

## 6. How we check it

1. The playtest bot thread reports, per scripted run: long-way time with one and with two carriers, planted-route times, catches, max alarm (asked 2026-12-15).
2. After 5b item 9 lands, every run writes a `run_summary`. A small script (future: `tools/summarize_runs.py`) turns a folder of logs into the section 3 table.
3. Real sessions use `docs/design/PLAYTEST_FEEDBACK_FORM.md`. Two numbers decide most tuning: "How tense was the getaway (1 to 5)" and "Did getting caught feel fair (1 to 5)".

**Tuning knobs, in the order to turn them:** prize carry speed → collapse event times → guard posts → `detect_rate` → `view_range` → alarm cooldown. Change one per session.
