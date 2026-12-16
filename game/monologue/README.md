# THE MONOLOGUE

A caught hero is put "on stage" while the villain rants (intercom/TV, or in person once he is home). The hero flatters him to keep him talking, teammates see the clock and can finish the heist or free them. When his **Patience** runs out the hero goes to the normal capture outcome.

Preview (no network): `godot --path game res://monologue/monologue_preview.tscn` (1/2/3 pick, TAB teammate view, V villain, I Insomniac, B Vain, R rescue). Screenshots in `docs/screenshots/monologue/`. Test: `game/tests/test_monologue.gd`.

## Loop
- Round every ~4 s: the villain says the next speech line, the hero gets 3 flattery options (one great, one okay, one that backfires, order shuffled, no set repeats until all were used). 3.8 s to pick, then a 0.8 s reaction beat.
- Patience drains constantly. great +22, okay +8, bad -28, timeout -28 (a timeout is a bad pick). Start 70, max 100, drain 4/s.
- Traits (data in JSON): **Insomniac** = immune, `start()` is refused and goes straight to the outcome. **Vain** = looks flattery (`"looks": true` sets) gains count x2.
- Mime: same loop, every line is a caption and every choice a charade (`"silent": true`).

## Files
`monologue.gd` (node, API, RPCs) / `monologue_meter.gd` (pure maths + tuning consts) / `monologue_data.gd` (JSON load + validate) / `monologue_stage.gd` (caught hero UI) / `monologue_strip.gd` (teammate HUD) / `monologue_rescue_prop.gd` (Interactable) / `monologue_lines.json` (all writing: speech, choices, reactions, finale; Collector 15 speech + 18 sets, others 6 to 8 sets).

## API (`Monologue`, add ONE instance to the level/world scene on every peer, same node path)
- `start(peer_id, villain_id, traits := []) -> bool` host only. false = refused/busy/unknown (outcome already ran).
- `stop(reason := "stopped")`, `rescue(by_peer)` host only; neither runs the outcome.
- Signals: `started(peer, villain)`, `ended(peer, reason)` (patience | rescued | stopped | refused | busy), `distracted_changed(on)`, `refused(peer)`, `picked(kind, delta)`.
- `is_distracted()`, `distracted_near(pos)` (within `DISTRACT_RADIUS` = 20 m of the caught hero or `stage_position`).
- `outcome: Callable` `func(peer_id, reason)`; default finds the `players` node with that `peer_id` and calls `knock_out()`.
- Networking: host runs the meter; the caught client calls `submit_pick(slot)` which RPCs the host (sender and round id validated). Host broadcasts `_net_start/_net_round/_net_result/_net_end` (reliable) and `_net_sync` patience at 5 Hz (unreliable). Late joiners get `_net_start`. Offline it all works locally. Only one monologue at a time: a second catch while busy goes straight to the outcome.

## Hooks for the main thread (do not edit game/ai from here)
1. **Start on catch**, `world/guard_setup.gd::_on_caught`, replace the `p.knock_out()` loop with:
   `if not monologue.start(peer_id, villain_id, traits): pass` (the default outcome already knocks out on refuse/busy), keep `raise_alarm(...)`. Set `monologue.outcome = func(pid, _r): ...knock_out()` if the outcome should also e.g. teleport to the cell.
2. **Guard AI ignores heroes**: in `GuardBrain`/manager sight checks, skip targets when `monologue.distracted_near(guard_pos)` (or connect `distracted_changed` and set a flag on all guards). Spotting/chasing already in progress can be left alone or dropped; designer's call.
3. **Rescue prop**: place a `MonologueRescueProp` (set `.monologue`, or `monologue_path`) at the villain's TV/intercom console or throne, reachable from the heist route. Interacting calls `rescue()`. Also freeze or hide the caught hero's movement while `active` if wanted (the hero is not knocked out during the monologue; that is by design so they can pick).
4. UI builds itself (`auto_ui`): caught peer gets `MonologueStage` (CanvasLayer 30), everyone else `MonologueStrip` (layer 25). Both use `capers_theme.tres`.
5. Per-run trait roll: pass the villain's rolled traits array to `start()`.

## Open tuning numbers
`monologue_meter.gd`: START_PATIENCE 70, DRAIN 4/s, deltas 22 / 8 / -28 / -28, CHOICE_TIME 3.8, REACT_TIME 0.8. `monologue.gd`: DISTRACT_RADIUS 20, sync 0.2 s. Vain multiplier lives in JSON (2.0). Question: should a rescued hero get a short invulnerability window (like revive grace)? Typical run: an all-okay player lasts ~12 s, a perfect player is stable, a never-picking player lasts ~5 s.
Not done: audio/voice barks (hook `picked`), per-villain stage props/portraits (the portrait is a letter placeholder), strip uses text blocks (Nunito renders them a bit chunky).
