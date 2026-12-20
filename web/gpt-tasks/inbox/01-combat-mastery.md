## Goal

Find out why “spamming still wins” in BOMBA (code name SHARDBORN). A practiced player should have good reasons to change tactics when the enemy, terrain or teammate changes.

## What it changes

Add a shared playtest scorecard and a per-player loot budget experiment. The comparison uses the same fights and builds. All proposed tuning below is conditional on test results.

## What it depends on

Reviewed [STATUS](https://github.com/abood579salih-code/shardborn/blob/main/docs/STATUS.md) and the task README. No previous verdicts found. Source observations use d5761a4, before the now-live combo and status changes. Recheck findings on main. Gameplay owns the skill pass, pacing and second-element options. Enemies & levels owns encounters. Interface owns cues. STATUS already reports roughly double incoming damage for a spam bot versus a moving player on Hard. This audit tests a different question. Can a moving player win by repeating one attack? No new playtest results are claimed.

## Open questions

- The player decides run length and second-element controls after Gameplay’s proposal. Which option passes §5?
- Should squads receive more picks per person? I recommend parity.

# 01 · Combat mastery and co-op reward audit

## 1. Make the combat feedback trustworthy first

**A — Penalize repeated inputs. B — Reward correct outcomes. Choose B.** Holding a beam on a vulnerable target is correct play. Holding it on a mirror should feel obviously wrong. Test these three cases before adjusting damage.

| What the source does | Why it matters | Recommended rule and check |
|---|---|---|
| Damage numbers, leech accumulation, skill-hit checks and damage-based ultimate charge occur before the host resolves defenses. | A neutral 30-damage, low-knock hit on a fresh frontal Bulwark shows 30 and grants 2.4 percentage points of base ult. Only 2.4 HP comes off. A reflected attack can show positive damage while dealing zero. | Keep immediate contact sparks. Show resolved damage and a shield or reflection cue. Pay leech and damage-based ult on direct HP removed, capped at remaining HP. Zero for reflected, immune or dummy hits outside practice. Shield example pays 0.192 points. Verify solo and as guest. |
| Heavy means ≥40 modified damage or ≥8 knockback. Two Power cards multiply damage by 1.69. | Earth’s 24-damage tap becomes 40.56, rounded to 41. It can now break a shield as reliably as a charged attack. | Judge armor break on pre-bonus impact and knockback. A tap stays light at every build tier. Fully charged 48-damage Fissure and kicked stones still break. Explicit armor-breaking upgrades can override. |
| An exposed enemy can pay 6 skill every 0.25 s. A combo pays 20. Apex starts at 85 and grants +25% damage, +50% ult gain and +10% speed. | Four qualifying ticks in under a second can outpay a combo. A reflecting Prism also carries the exposed flag. | Test +10 on first successful punish per player per opening, then +2 per further distinct cast, maximum +14 per opening. A reflected hit earns nothing. Keep combo rewards. Compare slow Earth with sustained Lightning. |

**One diagnostic encounter.** In Pillar Court wave two, attack the shield, charge through it, then replay and flank. Give each outcome a distinct sound and shape. Ask how to beat the shield. “Get more damage” means feedback failed.

Source trail · [combat](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/combat.ts#L343-L360) · [enemy defenses](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/enemies.ts#L184-L235) · [exposure](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/enemies.ts#L840-L857) · [skill meter](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/flow.ts#L21-L54) · [cards](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/upgrades.ts#L35-L43)

## 2. Give each hero a different hard decision

Check the merged starter combos with one contextual cue after a near miss. Compare identical builds and encounters.

| Hero | Current opportunity | Test the decision, then tune only if it fails |
|---|---|---|
| Fire | A lash builds 11% Heat. The stream builds 26%/s. A regular vent costs 1.3 s. Firebreak can spend Heat. | Put a Brute behind a pack. Spend early to clear the pack or carry heat into the Brute’s recovery. Compare against holding stream for 20 s. If venting wins both, move 10% of stream damage into the hot spend. Cue “Release into Firebreak” near 80%. |
| Water | Wet regeneration is 45%/s against Current’s 20%/s cost. Dry regeneration is 5%/s. | Let Current feel powerful in a pool. Aim a mortar there and offer a route to the next pool. If camping wins three waves, test 12%/s wet regeneration only during channeling. Avoid another global whip nerf. |
| Earth | Stock up to three stones. With stones held, primary kicks the oldest instead of charging Fissure. | Present a shield now and a distant caster off to one side. Spend the final stone to break the shield, then line up both targets, or save it for the caster. Show the next primary icon as stock hits zero. Check whether players can predict it before adding a manual toggle. |
| Air | Lift fills in about 3.1 s airborne or 1.75 s above 12 m/s. Ground grace is 0.3 s. | Compare stationary hops with a fast rooftop circuit. If both sustain full Lift equally, cap slow airborne gain at 70% Lift and let speed or an aerial direct hit earn the rest. Preserve hover for aiming. |
| Lightning | Full Static turns Blink into up to six 45-damage hits within 9 m and empties the meter. | Put a dangerous lane between two groups. Blink early for safety or hold for a central discharge. If waiting always wins, test refunding 25% Static for an early evasive Blink through an active lane, once per 8 s. Show the landing radius before commitment. |

Source trail · [hero kits](https://github.com/abood579salih-code/shardborn/tree/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/kits) · [starter combos and unlocks](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/talents.ts#L59-L66). For every starter, try spamming, then watching the cue. Aim for 4 of 5 new players landing it intentionally within three coached attempts. A failed combo should still produce the ordinary legal move.

## 3. Check the skill pass for unintended losers

Run the same route before and after Gameplay’s movement and hitbox pass. Compare ground lines, area attacks and direct projectiles separately.

- **Pillar Court.** Compare a ground flank, a slide-jump to a ledge and a slam from above. Record seconds to first rear hit, incoming hits and whether the player can exit. If elevation wins all three, try the encounter again with ranged enemies watching the ledge.
- **Slam.** At gravity 26, the normal 2.5 m minimum drop gives about 30% base damage, 6 m gives 60%, and 13 m reaches 100%. Bounce within 0.3 s to escape. Compare a 6 m drop onto a caster with staying high. A slam that kills everything and always escapes leaves no decision.
- **Precision.** Compare 20 shots from open ground and 20 at a cover edge, in third person. Flag more than one apparently aligned shot per set striking cover. Check whether hits to a head accidentally bypass a raised shield. Compare time to kill for a skilled direct attacker and a skilled ground attacker before and after crits. Investigate a relative shift over 15%. Do not stack my earlier blanket 1.5× on top of exposure.

[Movement](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/player.ts#L186-L206) · [landing](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/player.ts#L332-L335) · [slam curve](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/kits/kit.ts#L55-L57) · [third-person aim](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/game.ts#L974-L1006)

## 4. Fix the co-op reward curve before extending runs

I counted both levels’ 16 non-boss main waves on Normal. Each wave rounds its scaled count, then duplicates enemies from the **front** of its list. Specials often come first. Players get personal copies. Assume every kill registers. Exclude missed pickups, side maps, bosses, retries and talents.

| Players | Enemies | Loot-eligible elites | Mean Shardstones per player | Mean Embers per player |
|---:|---:|---:|---:|---:|
| 1 | 131 | 20 | 4 | 13.2 |
| 2 | 201 | 40 | 8 | 23.1 |
| 3 | 262 | 40 | 8 | 26.4 |
| 4 | 332 | 60 | 12 | 36.3 |

Each eligible elite averages 0.20 stones and 0.36 Embers. Others average 0.054 Embers. At +3% multiplicative damage per Ember, collecting 13 gives **1.47×**, collecting 36 gives **2.90×**. Those are illustrative end values. Four-player boss health is only 2.8× solo before phase mechanics. Record Ember counts alongside boss times.

**A — Add HP. B — Separate build rewards from headcount. Choose B.** Test separately.

1. Roll Embers and Shardstones against the original wave list once. Spread those drops across actual enemies. Keep extra health and ult pickups available separately. Rotate duplicated enemies through the list to avoid disproportionately cloning elites.
2. Reconcile the menu count with the seven scheduled decisions, including the transition after Stormheart. Count random Shardstone drafts separately. A four-player run could see 19 choices per player before side loot, against 11 solo. Test converting excess stones into a reroll on the next draft if menu time stays high after normalization. Preserve purchased starting talents.
3. Keep the 40/70 Shard combo costs fixed. Record time to first affordable combo and first intentional use. If testers buy a move and cannot explain it, trial a preview on Landing dummies before changing prices.
4. Give Gameplay the split between meaningful combat, cleanup, travel, drafts and retries. If runs feel short, inspect boss openings skipped and enemies dying before their first telegraph. If slow, measure the last 10% of each wave. Withdraw my earlier 38-minute target until we have that split.

[Wave lists](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/level.ts#L463-L497) · [Rimefall](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/levels/frost.ts#L113-L133) · [spawn and loot](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/game.ts#L447-L470) · [drop odds](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/drops.ts#L20-L38) · [draft count](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/game.ts#L799-L804)

## 5. A fair test for Claude’s second-element options

Keep Q and F available for their existing roles in the baseline. Test each candidate at identical progression with Fire/Water first. Use the same two situations.

1. **Three enemies guarding an exit.** Ask for a deliberate joint attack with both elements while solo. Then ask the player to delay it until the third enemy arrives. If routine basic attacks trigger it early, the player lacks control.
2. **A teammate goes down in the next volley.** Check whether the player can save the setup, reposition or spend it to cover the two-second revive. A useful rescue counts even if personal damage drops. Repeat with another Fire player attacking the same enemy. Allies must never steal a setup or become required to complete it.

Prefer the candidate with the fewest additional inputs that passes all three gates. Four of five testers must repeat the solo combo twice after one demonstration. At least three must deliberately delay it. No stolen setup or duplicate payout in 20 shared-target attempts. Repeat with Earth/Air to expose any dependency on projectile hits.

**Existing reaction risk.** Water hitting Stagger triggers Mud, which reapplies Stagger for 3.5 s. Reactions award 9% base ult each. Test Earth once, then Water repeatedly on a durable neutral target. If control and payouts persist, require a fresh external application of Stagger for another Mud. Also test zones directly above one another on different ledges. Horizontal overlap alone can combine them.

[Reaction rules](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/elements.ts#L76-L83) · [Mud](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/enemies.ts#L538-L542) · [ult](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/combat.ts#L317-L319) · [zones](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/zones.ts#L89-L136)

## 6. Make optional maps genuinely optional

Each clear currently rolls two boss packages, giving two Shardstones and four Embers per player if collected. Clearing both adds four menus and about +26.7% multiplicative damage from eight Embers alone. Compare current rewards with one boss package plus 10 permanent Shards. Prefer the latter if players describe the detour as required. Check first-time and fully upgraded profiles separately.

| Existing map | Keep | Mastery test |
|---|---|---|
| Rising Tide | Water climbs 0.11 m/s, reaching its cap in 100 s. | Test camping the highest shelf against climbing through three firing positions. If camping wins, alternate ranged spawn angles. |
| Mirror Duel | Champion learns repeated move categories. | Check whether players notice the existing mirrored move icon during the 0.5 s warning. Compare one sustained attack with four players firing once. If innocent players get reflected before they can react, count distinct casts per owner. |

[Portal and rewards](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/game.ts#L563-L601) · [mirror behavior](https://github.com/abood579salih-code/shardborn/blob/d5761a403a01ea2fcfc08a0e0f0ca8e8fc39b41b/src/game/enemies.ts#L828-L837). Before trusting combat stats, check the 0.5 s combo attribution window against delayed attacks. The end screen labels reactions “Combos.” Separate the two counts.

## 7. Decide from play, in this order

1. **Trust.** Repeat the shield, mirror and Mud checks on host and guest, including a delayed projectile followed by a different move. Require consistent results before tuning.
2. **Mastery.** Five testers each replay Pillar Court on the same hero and build. Alternate the order of basic-only, repeated best rotation and adaptive play. Match movement across conditions. Test cover separately because beams and area attacks currently ignore walls. Record clear time, damage taken, downs, first successful counter and one sentence on the most satisfying moment. Target 15–30% faster adaptive clears than a fixed rotation, or 25% less damage at similar speed. If the same routine wins every layout, change enemy positioning before adding cooldowns.
3. **Pacing.** Compare three full Normal runs per party size before and after reward normalization. Log drops generated, collected and spent separately, plus menu seconds, boss phases seen and wipes. Aim for median choices per person within one across sizes and less than 15% of elapsed time in menus. These samples are directional.
4. **Fun.** Offer a voluntary replay with the same build. Ask what they want to try differently. If players can name a new route, timing or spend, test it. If everyone only wants a bigger number, revisit the encounter. 

**Cost and stopping rule.** First pass uses a stopwatch, fight recordings and a manual tally. Allow 5 × 25 minutes for the hero screen. Only if a discrepancy reproduces, budget a separate Gameplay balance variant for the loot trial. Twenty-four 20-minute runs would cost eight lobby-hours. Start with solo and four-player extremes. Stop if pickup losses already erase the modeled gap and choice counts are within one. No new arena, art or telemetry required for the first pass.

**One row per player per fight** — build revision, party size, host/guest, hero, talents, island, input strategy, seconds, hits taken, downs, first counter, ult gained, Embers, drafts, menu seconds, replay choice, player quote.

### What survives from the earlier benchmarks

- **VERIFIED** [Gunfire Reborn](https://store.steampowered.com/news/posts/?appgroupname=Gunfire+Reborn&appids=1217060&enddate=1764666005&feed=steam_community_announcements) describes an Arcane Insight talent triggered at six total Ascension levels. Test earned specialization milestones.
- **VERIFIED** [Hades](https://hades.wiki.gg/wiki/Hades%3ABoons) gives core actions individual boon slots. Keep F replacements explicit.
- **VERIFIED** [Risk of Rain 2](https://store.steampowered.com/app/632360/Risk_of_Rain_2/) scales both player and enemy power. Measure both curves together.
- **VERIFIED** [Spellbreak](https://blog.playstation.com/?p=340440) offered an offhand spell and sorcery. Test whether one secondary decision earns its complexity first.

Earlier comparative minute and pick ranges were **INFERRED** estimates. Do not use them as acceptance criteria.
