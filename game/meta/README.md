# game/meta: the home base between heists

Pure RefCounted/static GDScript. No autoloads, no Net, no Log, so it runs under `godot -s` and in menus alike.
Tests: `game/tests/test_meta_core.gd`, `test_meta_news.gd`, `test_meta_hq.gd` (run by `tools/run_tests.sh`).

| File | Job |
|---|---|
| `meta.gd` (`Meta`) | Facade: load/save profile, `submit_run`, pass-throughs |
| `meta_profile.gd` | Fresh profile and repair of anything read from disk |
| `meta_save.gd` | JSON on disk, temp file + `.bak`, corrupt files kept aside |
| `run_report.gd` | The run report dictionary and its sanitizer |
| `meta_rules.gd` | Unlock rules used by cosmetics and special trophies |
| `crew_records.gd` | Lifetime stats, crew list, funny records board |
| `hq_tree.gd` (`HqTree`) | The 40-node HQ tree (`data/meta_hq.json`) |
| `newspaper.gd` (`Newspaper`) | Deterministic tabloid front page for a run |
| `cosmetics.gd` (`Cosmetics`) | Hats, colours, emotes (`data/cosmetics.json`) |
| `trophies.gd` (`Trophies`) | Trophy catalog, awards, trophy-room slots (`data/trophies.json`) |

## Meta public API

```
Meta.save_path: String                       # default user://capers_profile.json (tests point it elsewhere)
Meta.load_profile() -> Dictionary            # read + repair, becomes the current profile
Meta.profile() -> Dictionary                 # current profile (loads on first use)
Meta.set_profile(p: Dictionary) -> void      # replace current profile, no write
Meta.save_profile() -> Error
Meta.submit_run(report: Dictionary) -> Dictionary          # apply + save; the one call a heist makes
Meta.apply_run(p, raw_report, now_unix := 0) -> Dictionary # same, pure, no disk
Meta.fame_for(report: Dictionary) -> int
Meta.scrapbook() -> Array                    # newspaper pages, oldest first, at most 50
Meta.hq_buy(node_id: String) -> Dictionary   # {ok, reason, cost}, saves on success
Meta.equip(cosmetic_id: String) -> bool      # saves on success
Meta.trophy_room() -> Array                  # Trophies.room(profile())
Meta.record_board() -> Array                 # CrewRecords.board(profile())
```

`submit_run` result: `{counted, fame_earned, fame_total, new_trophies[], unlocks[], records[], page{}, page_index, outcome}`.
`counted` is false when that `run_id` was already submitted (safe to call twice).

Fame: the report's own `fame` if > 0, else `rank base (S800 A520 B320 C180 D80) + score/100`, +8% per heat level.
A loss pays 25% of that, at least 30.

Other classes: `HqTree.can_buy(profile, id)`, `HqTree.buy(profile, id)`, `HqTree.blocker(profile, id)`, `HqTree.affordable(profile)`;
`Cosmetics.by_slot("hat"|"colour"|"emote")`, `is_unlocked`, `equip`, `unequip`, `refresh`; `Trophies.room(profile)`
(slot ids `slot_00`..`slot_33`), `Trophies.rarity(id)`; `Newspaper.make_front_page(report)`.

## Profile dictionary

```
version, created_unix, last_played_unix
fame (spendable), fame_total (lifetime), runs_played, runs_won, wipes
hq_nodes: [node ids]            flags: {rescued_<hero>: true}
villains_beaten: {villain: n}   stats: {key: lifetime number}
crew: {name: {first_unix, last_unix, runs, visits, stats{}}}
records: {id: {value, holder, unix, run_id}}
trophies: {id: {count, first_unix, crew[], run_id}}
pages: [front pages, max 50]    photos, history, capsules, seen_runs (last 50 run ids)
cosmetics: {owned: [ids], equipped: {hat, colour, emotes[max 4]}}
```

Front page: `{masthead, headline, subhead, byline, blurb, outcome ("WIN"|"BUSTED"|"ABANDONED"), stamp, date, seed, level, prize, villain, crew[], run_id, unix, rank}`.
The same report always yields the same page (seeded from run id, level, end time, prize, villain).

Unlock rule types (cosmetics and special trophies): starter, fame_total, runs, wins, wipes, villain, stat, record, trophies, hq_node, crew_size, photos, anniversary.

## Hookups (one-liners other threads must add)

- **End of a heist (host, and each client with the report the host sends):**
  `var results := Meta.submit_run(report)` then show `results["page"]`, `results["new_trophies"]`, `results["unlocks"]`.
  Build `report` with `RunReport.make(won, villain, level)` and `RunReport.add_player(report, name, stats, extracted)`,
  then set the optional keys below. Only `won` matters for correctness; fill `run_id` (RunReport.make does) so double submits are ignored.
- **Report keys** (see `run_report.gd:3-22`): `won`, `run_id`, `ended_unix`, `level`, `villain`, `rank`, `score`, `cash`, `fame`, `heat`,
  `prize`, `loot[]`, `abandoned`, `rescued[]`, `awards[{title, who}]`, `stats{duration_s, alarms, fusions, collapse_left_s}`,
  `players[{name, extracted, stats{busted, knockouts, revives, high_fives, high_five_streak, high_five_air_m, loot_kg, noise, emotes}}]`.
- **Quit to menu mid-heist:** set `report["abandoned"] = true`, `won = false`, then `Meta.submit_run(report)`.
- **Main menu / HQ screen:** `Meta.load_profile()` once at startup; `Meta.hq_buy(id)`, `Meta.scrapbook()`, `Meta.trophy_room()`, `Meta.record_board()`.
- **Player model / lobby:** `Cosmetics.equipped(Meta.profile())` gives `{hat, colour, emotes[]}`; `Cosmetics.item(id)` has the parts to draw.
- **Gameplay unlocks:** query `HqTree.is_owned(Meta.profile(), "hm_nitro_pizza")`; roster heroes freed in a run go in `report["rescued"]`.
