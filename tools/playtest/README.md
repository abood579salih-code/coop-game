# Level 01 automated playtest

Four real game processes (1 host + 3 clients on localhost, headless) play Level 01 with bots, then `analyze.py` turns
their logs into findings. No game file is changed: `game/tests/playtest/playtest_main.tscn` runs `main.tscn` and swaps
each peer's own Player input for `playtest_bot.gd` once it spawns.

```
tools/playtest/run_playtest.sh                     # all scenarios once (~8 min)
RUNS=3 tools/playtest/run_playtest.sh explore      # repeat; explore uses a new seed each run
python3 tools/playtest/analyze.py /tmp/capers_playtest   # writes report.md + findings.json there
```

| Scenario | Bots | What it checks |
|---|---|---|
| `route` | route_host, route_cases, route_street, route_crown, guards off | The whole loop: plant the car, case lever L1, vault keypad k1, all six canisters, a Grow+Phase high five, grab the Centerpiece, extract by the car. |
| `route_guards` | same, guards on | How far the same plan gets with guards (KOs, spotted, caught, alarm). |
| `explore` | 4 x explore, guards on | Random navmesh targets, sprint/jump/crouch/powers/interact at random: stuck spots, falls, sequence breaks. |
| `longway` | route_longway + idle, guards off | No plant: carry the prize out the long way. Times the carry. |

What the bots report (test log `pt_*` events, see `playtest_bot.gd`):
- `pt_stuck` / `pt_gave_up`: no 0.5 m of progress for 2.5 s while moving (position, aim, target, nearby closed gate).
- `pt_unreachable`, `pt_reach`: the navmesh cannot get within use range of an objective or exit.
- `pt_below_floor` (y < -1.5) and the level's own `fell_out`.
- `pt_inside_closed_gate`: standing inside a gate that is still closed (got past it without opening it).
- `pt_assist`: the route needs a gate the bots cannot open yet (dock shutter from the street needs Shrink's vent, a
  Doodle ladder or the Big Guy), so the bot is teleported just past it and the run goes on. Listed as info.
- `pt_snap` every 0.5 s on every peer (wall clock, players, phase, gates, carrier, alarm): `analyze.py` lines peers up
  and flags position desyncs (> 3 m for 1.5 s) and state desyncs (client differs from host for 2 s).
- Engine errors and warnings from every process's output, and processes that exit without a clean `quit`.

Known limits: bots do not script powers to get in (hence the assist), do not avoid lasers or guards, and the keypad
needs no code yet. Godot 4.8 on PATH (or `GODOT=...`).
