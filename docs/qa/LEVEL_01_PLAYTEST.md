# Level 01 "Opening Night": automated playtest findings

Harness: [`tools/playtest/`](../../tools/playtest/README.md). Each run is 4 real game processes (1 host, 3 clients,
localhost, headless) driven by navmesh bots. Re-run with `tools/playtest/run_playtest.sh` then
`python3 tools/playtest/analyze.py /tmp/capers_playtest` (writes `report.md` next to the logs).

Last run: 2026-12-15, commit `efd178c` (branch `claude/project-thread-ruot4w`), 7 runs (route, route with guards x2,
long way, random explore x3). Positions are world metres `[x, y, z]`; cells are `[col, row]` on the 2 m grid.

## Re-run 5 (commit `f9be058`, 8 more game commits)

Same numbers as re-run 4: planted route 78.3 s, carry 36.0 s, 12.0 s collapse left; long way carry 37.6 s, 10.5 s left;
0 high findings, 0 engine errors, 31/31 route goals. Terrace soft-lock and the desync near spawn were not seen again.

Open, low: explorers repeatedly stop at `[52.4, 0.0, 21.6]` (cell 26,10 ground, seen in 3 separate runs, the lobby side of the
atrium door) and at `[27.6, 0.0, 13.3]` (cell 13,6, gallery to atrium door). Both free themselves after a few jumps, so these
are snags, not traps. Check the door thresholds by hand.

## Re-run 4 (commit `141fd3c`, 29 more commits on the main branch)

| run | result | exit | lair to exit s | prize carry s | collapse left s | max alarm | KOs | spotted | caught |
|---|---|---|---|---|---|---|---|---|---|
| route (guards off) | extracted | getaway_car (truck) | 78.2 | 36.0 | 12.0 | 2 | 2 | 0 | 0 |
| long way (no plant) | extracted | long_way | 53.1 | 37.6 | 10.5 | 1 | 1 | 0 | 0 |
| route + guards | not finished | | | | | 2 | 2 | 7 | 4 |
| explore x2 | not finished | | | | | 2 | 1 to 2 | 6 to 7 | 4 |

Same bots and times as re-run 3, but collapse time left dropped from about 54 s to 10 to 12 s (one carrier): the
collapse timer was shortened on the main branch. That is inside the 0 to 15 s target. 0 high findings, 0 engine errors.
All 31 route goals pass. Terrace soft-lock: not seen as before, but a guards-run bot got stuck at `[46.4, 6.0, 36.5]`
(cell 23,18 upper, next to the old spot) on the way to the dock lever L2, so check that corner by hand.

## Re-run 3 (commit `af2ca5e`, stakes fixes merged: heavy prize, holding cells, turnstile, front door shutter, laser alarm, Swap y >= 5)

| run | result | exit | lair to exit s | prize carry s | collapse left s | max alarm | KOs | spotted | caught |
|---|---|---|---|---|---|---|---|---|---|
| route (guards off) | extracted | getaway_car (truck) | 79.6 | 36.0 | 54.3 | 2 | 2 | 0 | 0 |
| long way (no plant) | extracted | long_way | 53.1 | 37.6 | 52.5 | 1 | 1 | 0 | 0 |
| route + guards | not finished | | | | | 2 | 2 | 6 | 4 |
| explore x2 (2 min) | not finished | | | | | 2 | 2 | 7 to 14 | 5 to 6 |

One bot carries the prize (the bots do not use the second-holder grab), so these are solo-carry times at 3.8 m/s.
Every route goal passes (31/31), including Swap from the mezzanine and the keypad.

- Turnstile jump: **fixed**, no bot got past it. `_rpc_bark` errors: **fixed**.
- Long way: carry went from 16 s to 37.6 s (solo), 52.5 s of collapse left.
- Guards run: bots that get caught end up in the holding cells (`[70..78, 0, 4..8]`) and the others cannot finish
  the route in time (no rescue scripted). Not a bug; the analyzer now ignores bots waiting in a cell.
- **Open, serious: soft-lock on the terrace at `[47.3, 7.1, 36.6]` (cell 23,18 upper).** One explore bot stood there
  (y 7.1, 1.1 m above the upper floor) and never got off for the rest of the run, 9 give-ups. Jumping and walking did not free it.
- **Open, unconfirmed: position desync** in the guards run: a client saw another player 8.4 m from where that player was
  for 1.5+ s at `[23.0, 0.0, 53.8]` (street, near spawn). Possibly a teleport (cell release or rescue) smoothing; seen once.
- Low: `Parse JSON failed` from `meta_save.gd:32` appears when 4 test processes write the same `user://` profile at once.
  Test setup only, not seen with one game per machine.

## Re-run 2 (commit `6e13bd8`, after the gadgets, controls and art merges)

Bots were updated for the new vault keypad (`Keypad_k1`, the bot types the code it reads from the node) and the getaway
truck (`GetawayTruck`, interact to board, run ends on `extracted`).

| run | result | exit | lair to exit s | prize carry s | collapse left s | max alarm | KOs |
|---|---|---|---|---|---|---|---|
| route (guards off) | extracted | getaway_car (truck ride) | 69.5 | 27.3 | 62.7 | 0 | 3 |
| long way (no plant) | extracted | long_way | 31.6 | 16.1 | 74.0 | 0 | 1 |

Status of the first findings:
- 1 Turnstile jumpable: **still open** (long-way run, `[65.2, 1.3, 26.6]`).
- 2 Long way too short: **still open**, 16.1 s carry. `carry_speed` is still not read by any `.gd`, and nothing closes the front door.
- 3 `_rpc_bark` errors: **fixed**, 0 in every log.
- 4 Swap canister from the plinth: **changed**. The route_crown bot now gets stuck at `[40.4, 0.4, 20.6]` (cell 20,10, 3 m short of the old spot)
  and never reaches the canister, probably the new statue geometry. Check by hand that Stretch and Pocket Rocket still reach it.
- Lasers still knock out without raising the alarm (3 KOs, alarm 0).
- 9 (`Log` after disconnect) no longer printed.

## First run (commit `efd178c`)

### Run numbers

| run | result | exit | planted | lair to exit s | prize carry s | collapse left s | max alarm | KOs | spotted | caught |
|---|---|---|---|---|---|---|---|---|---|---|
| route (guards off) | extracted | getaway_car | car | 53.7 | 11.6 | 78.7 | 0 | 3 (all lasers) | 0 | 0 |
| route + guards #1 | extracted | getaway_car | car | 82.1 | 34.1 | 56.2 | 2 | 11 | 12 | 9 |
| route + guards #2 | extracted | getaway_car | car | 80.2 | 22.1 | 68.3 | 2 | 10 | 12 | 8 |
| long way (no plant) | extracted | long_way | none | 31.4 | 16.0 | 74.2 | 0 | 1 | 0 | 0 |
| explore x3 (2 min each) | n/a | | | | | | 2 | 20 to 28 | 38 to 48 | 25 to 38 |

All 27 route goals succeeded in every route run (plant, case lever L1, keypad k1, six canisters, Grow+Phase high five,
Centerpiece, exit). No position or state desync between host and clients was seen in any run (checked every 0.5 s).
No player fell below the floor.

## Findings

### High
1. **Turnstile can be jumped.** Bots that run at the closed `turnstile` gate hop onto it (stand at y 1.3 to 1.4) and drop
   on the other side, so the keycard (behind guard g2) is never needed. Seen 18 times in every explore run and in the
   long-way run. Repro: stand at `[65.1, 0, 26.4]` (cell 32,13, south side), face north, sprint + jump. Lands on top at
   `[64.7, 1.4, 27.3]`.
2. **Long way is far too short: 16 s carry vs 70 s design.** Vault to `Exit_long_way` in 16.0 s with the prize. The
   carrier is not slowed (`carry_speed_mult` 0.6 in the JSON is not applied), the front door is open (its shutter never
   drops at collapse start), and the turnstile can be jumped (1). Repro: `RUNS=1 tools/playtest/run_playtest.sh longway`.
3. **Guard barks: clients send an RPC the host rejects.** Every guards-on run logs `RPC '_rpc_bark' is not allowed on
   node .../Level01/GuardAI from: <client id>. Mode is "authority"` 15 to 18 times per client. `guard_manager.gd`
   `_on_brain_bark` calls `_rpc_bark.rpc(...)` on clients too; it should only send from the host
   (`if multiplayer.is_server()`). Clients also show their own locally rolled bark line, so peers can see different lines.

### Medium
4. **Swap canister is grabbable by jumping on the statue plinth, with no power.** Design says Stretch from the
   mezzanine rail, Pocket Rocket, or the skylight. Bots got it standing at `[37.9, 2.1, 23.9]` (cell 18,11). And the
   mezzanine is too far: the closest walkable point there, `[39.0, 6.5, 15.3]`, is about 8.4 to 8.6 m from the canister
   `[39.0, 9.8, 23.0]` against an 8.0 m use range, so a plain grab from the rail does not work.
5. **Lasers knock out but never raise the alarm.** 3 laser KOs in the guards-off route run, alarm stayed 0.
   (Design question for the difficulty pass, not a crash.)
6. **Vault doorway snags.** With `vault_door` open, bots stop dead in the doorway at `[52.4, 6.4, 6.7]` (cell 26,3; note
   y 6.4, standing on something about 0.4 m high) and just inside at `[56.5, 6.0, 7.9]`. They get through after a few
   seconds of jumping. Likely a threshold or leftover door collider.
7. **Navmesh inside wall cells.** Random navmesh points were picked inside solid wall columns at ground level,
   e.g. `[53.1, 0.5, 2.8]` (cell 26,1, between atrium and gift shop) and `[27.3, 0.5, 10.1]` (cell 13,5, gallery/atrium
   wall). Bots got stuck against the wall at `[54.4, 0.5, 2.8]` and `[28.4, 0, 9.8]`. Guards using the navmesh could
   path into those spots.
8. **Snag at the anteroom to mezzanine door.** Two bots stuck at `[38.9, 6.0, 9.3]` and `[38.1, 6.0, 9.1]` (cell 19,4)
   heading out of the anteroom toward the street.

### Low
9. `Net._on_server_disconnected` calls `Log.event` after the peer is gone, which prints `The multiplayer instance isn't
   currently active` (`Log.gd:26`, `get_unique_id`) on every client when the host quits first. Test-log only.
10. The getaway-car exit zone centre `[9, 1.5, 43]` sits on the car plant spot; bots bump into the spot at `[9.4, 0, 42.7]`
    for a second before entering the zone.

### Not bugs (what the bots skipped)
- **Getting in.** From the street, the only ways in are the dock vent (Shrink, which is inside), the fire escape (Doodle
  ladder or Stretch), the Big Guy, or jumping the turnstile after the open front door. The bots do not script those
  powers, so they are teleported past the closed `dock_shutter` and the run goes on (`pt_assist` in the logs). Same for
  explore bots at the closed `vault_door` and `d_lob_cells`.
- The roof is on the navmesh but joined only by ladders and the fire escape, which the mesh does not link; explore
  bots now only pick targets they can walk to.
