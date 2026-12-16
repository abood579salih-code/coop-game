# Caper Awards

End of every run, before the newspaper: each player gets one funny, never cruel award picked from their real stats, presented one by one like an awards show. Every player always gets exactly one, and no two players share an award.

![card 1](../../docs/screenshots/awards/awards_card_1.png)
![card 2](../../docs/screenshots/awards/awards_card_2.png)

## Files
| File | What |
|---|---|
| `run_stats.gd` (`RunStats`) | Host-authoritative per-peer counters. `add(peer, stat, amount=1)`, `set_max`, `get_stat`, `snapshot()`, `reset()`, `register_peer()`, plus an `any_peer` RPC `report(stat, amount)` for client-side events. |
| `run_stats_watcher.gd` (`RunStatsWatcher`) | Optional. Observes what it can without edits elsewhere (see below). |
| `awards.json` | 30 awards (24 stat awards, 6 participation fallbacks). |
| `award_picker.gd` (`AwardPicker`) | Pure static picker: `pick(snapshot, players, awards, seed)`, `load_awards()`, `validate()`. |
| `awards_show.gd` (`AwardsShow`) | CanvasLayer ceremony. `host_run(snapshot)`, `start_local(results)`, `get_results()`, signal `finished`. |
| `awards_preview.tscn` | Fake 4-player show. `godot --path game res://awards/awards_preview.tscn` |

Test: `game/tests/test_awards.gd` (auto-picked up by `tools/run_tests.sh`).

## awards.json
Each award: `id`, `title`, `blurb` (`{name}`, `{value}`), `stat`, `mode`, `priority` (0-10, higher = rarer or funnier, handed out first), `fmt` (`int`, `secs`, `metres`), optional `min` / `max` / `require: [{stat, min?, max?}]`.
Modes: `highest` (strictly the top value, at least `min`), `lowest` (the lowest, only if players differ), `at_least`, `at_most`, `participation` (no stat, fallback). Ties are broken by the seed. Add awards by adding a line; `AwardPicker.validate()` (run in the test) checks ids, stats and placeholders.

## Wiring it in (host only)
1. Level root, once per run: `var run_stats := RunStats.new(); run_stats.name = "RunStats"; add_child(run_stats)`. Optionally `var w := RunStatsWatcher.new(); add_child(w); w.attach(run_stats)`.
2. After the heist ends (WON or LOST, before the newspaper): create `AwardsShow` once with the same node path on every peer (e.g. `var show := AwardsShow.new(); show.name = "AwardsShow"; add_child(show)` on all peers when the phase flips), then on the host `show.host_run(run_stats.snapshot())`. The host picks and RPCs the results; every peer plays the same show. `await show.finished`, then open the newspaper.

## What the watcher covers
`distance_m`, `longest_unseen_s`, `prize_carry_s`, `prize_dropped` (from `Player.carried_id`), `falls` (hard `Player.landed`), `extracted` (Game WON, upright players), `times_spotted` / `times_caught` (any node with `player_spotted` / `player_caught`, i.e. GuardManager), `big_guy_legs_s` / `head_s` / `arms_s` / `hat_s` (node with `roles`).

## One-line hooks for the rest (host side unless noted)
`stats` is the level's `RunStats`.
| Stat | Where | Line |
|---|---|---|
| `fusions_ok` | `fusion_system._resolve`, success branch, for `a` and `b` | `stats.add(a.peer_id, &"fusions_ok"); stats.add(b.peer_id, &"fusions_ok")` |
| `fusions_failed` | `fusion_system._resolve`, the `m.is_empty()` branch | `stats.add(a.peer_id, &"fusions_failed"); stats.add(b.peer_id, &"fusions_failed")` |
| `prize_dropped`, `prize_carry_s` | `vault_prize.gd` (only if you skip the watcher) | `stats.add(carrier, &"prize_dropped")` when carrier loses it; `stats.add(carrier, &"prize_carry_s", delta)` in `_physics_process` |
| `suit_collapses` | `big_guy.gd` when `busted` flips true | `for id in occupants: stats.add(id, &"suit_collapses")` |
| `times_spotted` / `times_caught` | guard code (only without the watcher) | `stats.add(peer_id, &"times_spotted")` / `&"times_caught"` |
| `revives_given` | where a revive completes | `stats.add(reviver.peer_id, &"revives_given")` |
| `alarm_raised` | whoever trips the alarm (laser, camera, door) | `stats.add(tripper_peer, &"alarm_raised")` |
| `powers_used` | `PowerController` on a successful use | `stats.add(peer_id, &"powers_used")` |
| `doodles` | Doodle power on placing a drawing | `stats.add(peer_id, &"doodles")` |
| `mime_tipped` | the Mime interaction | `stats.add(peer_id, &"mime_tipped")` |
| `monologue_saves` | Monologue: a flattery pick that extends the timer | `stats.add(peer_id, &"monologue_saves")` |
| `pet_time_s` | Display jar: while a player drives the pet | `stats.add(peer_id, &"pet_time_s", delta)` |
| `extracted` | collapse/extract (only without the watcher) | `stats.add(peer_id, &"extracted")` |
| any, from a client | client-only events | `run_stats.report.rpc_id(1, &"doodles")` (known stat names only, clamped to 100) |

`stats` can be found with `get_tree().current_scene.get_node("RunStats")` if you do not hold a reference.

## Results format (for the newspaper and Scrapbook)
`AwardsShow.get_results() -> Array[Dictionary]`, also what `AwardPicker.pick` returns, one entry per player in `peer_id` order:
```
{peer_id: int, name: String, color_index: int (0 red, 1 gold, 2 blue, 3 green),
 award_id: String, title: String, blurb: String (already filled in), value: float (the stat, 0 for participation)}
```
It is sent whole over RPC, so every peer's `get_results()` is identical after the show starts. Save it as-is in the Scrapbook (plain JSON types).
