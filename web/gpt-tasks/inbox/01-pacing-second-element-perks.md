## Goal
Make BOMBA fights come faster without flooding players with upgrades.

## What it changes
- Target 15 minutes on Normal, 2 levels, 8 fights each plus a boss, 6 drafts total.
- Offer 3 cards from 13 per hero, zero pure stats. No extra menus from loot.
- At Stormheart, replace draft 4 with one private elemental pairing choice. Teach 2 moves.
- Target 45-60 s per boss at every party size. Fix reward inflation before adding HP.

## What it depends on
Reviewed main [92210fe](https://github.com/abood579salih-code/shardborn/tree/92210fe255415c529cb5ee67dd54269e3abab19f), STATUS, task README and verdict 01. Gameplay owns implementation. Apply A1-A6. All BOMBA tuning below is proposed.

## Open questions
Four players need eight distinct elements under strict exclusivity. Five cannot supply eight. Recommend unique primary heroes and unique secondary picks within their own column, allowing overlap across columns only. If absolute exclusivity stands, add three secondary-only elements or cap at two players. Player decision required.

### Pacing
Keep the existing 2/3/3 waves across three combat islands per level. Count a wave as a fight. Aim for 32-45 s each, 0-2 s between waves, 6-10 s travel after each island. At 40 s per wave, two 55 s bosses, six 8 s drafts, six 8 s crossings and 54 s for transitions, total is 900 s. Optional routes add 90-150 s each. Prefer this over adding islands that stretch travel.

Draft after islands 1, 2, 3, Stormheart, then Rimefall islands 1 and 3. Keep F offers until equipped. Keep purchased starters outside these six. Extra Shardstones refresh an offer, never open another screen. Keep side packages pending feedback. Compare with current seven scheduled picks plus random drafts. Aim for zero party-size difference. STATUS reports 28 s solo vs 37 s four-bot Stormheart. First test a second distinct attack pattern during the short phase, skip extra forced downtime.

### Second element
Both options unlock after boss one. Offer only assignments leaving a legal completion for remaining players, excluding own primary. Resolve ties by rotating lobby order. Example primaries Fire, Water, Air, Earth can take Water, Fire, Earth, Air respectively. For each unordered pair use the same two outcomes either way round. Two learned per run, 20 designs total. Only owner inputs consume private setups. Allies crossing a friendly field automatically get 5 shield for 2 s, 6 s cooldown, no stacking or reaction payouts.

**A. Dedicated primer (recommended).** Tap rebindable R (reserve restart for end screens) to aim a secondary seal up to 18 m away, radius 3 m, lasts 5 s, 8 s cooldown. One key buys explicit intent without altering basic attacks. First listed fresh input aimed into seal consumes it alongside normal move. Shift qualifies on entry. Exclude lingering ticks.

| Pair | Sequence | Extra outcome |
|---|---|---|
| Fire + Water | R then LMB | Steam bursts for 45 in 4 m |
| Fire + Water | R then Shift through | Jet rises 5 m, mist blocks incoming shots for 1.5 s |
| Earth + Air | R then LMB | Stone lance pierces 12 m for 40 per foe |
| Earth + Air | R then RMB | Vortex draws foes within 5 m for 1.2 s then launches 3 m |

Cost is a binding, seal indicator and ownership state. Risk is routine R spam. Start cooldown on placement and let missed seals expire without refund.

**B. Combo infusion.** No new key. Landing a starter combo stores secondary energy for 6 s, once per 9 s. Next new RMB or airborne C spends it. Keep normal effects.

| Pair | Sequence | Extra outcome |
|---|---|---|
| Fire + Water | Starter then RMB | Boiling trail, 8 m, 12 damage/s for 3 s |
| Fire + Water | Starter then C | Steam dome absorbs 40 damage for 3 s within 4 m |
| Earth + Air | Starter then RMB | Three stone blades, 16 each, 10 m |
| Earth + Air | Starter then C | Ring lifts foes within 5 m for 1 s |

Cheaper HUD, harder access. A starter can leave both spenders cooling down. Reject B if testers must stop fighting to preserve a charge. Pilot only these two pairs first.

### Perks
Four shared plus nine native per hero. Fire example below. Cmn = common, Rar = rare. Offer at most one rare per draft from draft 3 onward. No duplicates. F replaces F. Preserve talent unlocks by mapping old IDs to successors.

| Rarity | Slot | Pick and immediate behavior |
|---|---|---|
| Cmn | Shift | Hair Trigger fires a free half-strength basic backward on exit, once per 4 s |
| Cmn | C | Vault leaves a spring on slam for 3 s, next ally or owner jumps 5 m |
| Cmn | passive | Slipstream leaves a 4 m speed trail after sliding, allies or owner ride it for 2 s |
| Rar | passive | Glass Core trades 25 max HP for a decoy that draws fire for 2 s after each slide, 7 s cooldown |
| Cmn | LMB | Triple Lash fans into 3 ribbons, one hit per enemy |
| Cmn | LMB | Slow Burn erupts at the endpoint after 0.6 s for 24 damage |
| Rar | LMB | Pressure Valve turns overheat into a 60-damage projectile but locks stream for 2 s |
| Cmn | RMB | Backdraft pulls from 4 m after 1 s, closing a ring traps foes for 1 s |
| Cmn | Shift | Afterburner drops 3 mines, last explodes at jet release for 25 |
| Cmn | C | Cinder Rain throws 6 bouncing sparks, 8 damage each |
| Rar | Q | Starburst replaces forward travel with 6 radial waves, max 2 hits per foe |
| Cmn | F | Flare Ward blocks one projectile and fires it back for 35, 16 s cooldown |
| Cmn | F | Solar Flare blinds nearby non-bosses for 2 s within 6 m, 12 s cooldown |

Merge Ring of Fire into Backdraft and Flashpoint into Afterburner. Rework Hair Trigger and Glass Core as above. Cut Power, Tempo, Focus, Vigor, Reach, Swift, Momentum, Battery, Overflow, Restless, Daredevil and Purist from drafts. Keep other heroes at nine native by folding overlapping evolutions into transformers. Disable proc chains. Test Slipstream against infinite slide loops before shipping.

### Benchmarks and quick checks
All rows **INFERRED** planning estimates for a completed session, not measured averages. Links give context only. Count combat rooms, major engagements or duels and deliberate build selections, excluding automatic pickups. Boss ratios are scenarios, not published scaling. Divide assumed effective boss HP factors of 3.2-4.8 and 2.4-4.8 by four equal attackers respectively. Treat these as low-confidence sensitivity checks only.

| Game | min | fights x seconds | picks / per min | gap s | boss time 4p/solo |
|---|---:|---|---|---|---|
| [Gunfire](https://www.reddit.com/r/GunfireReborn/comments/ls1gla) |45|30 x 55|15 / .33|15-30|~0.8-1.2x|
| [Hades](https://hades.wiki.gg/wiki/Hades%3ABoons) |30|35 x 35|15 / .50|5-15|solo|
| [Risk of Rain 2](https://store.steampowered.com/app/632360/) |50|6 x 120|10 / .20|continuous pressure|~0.6-1.2x|
| [Spellbreak](https://blog.playstation.com/?p=340440) |15|6 x 40|5 / .33|30-90|PvP|

Log one solo and one four-bot clear, compare drafts, travel and boss times. After one demo repeat each combo solo, delay it on purpose, then let an ally hit the setup first. Fail on theft or forced activation. No long tester protocol.