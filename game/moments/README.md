# Moments: framing the big beats (VISION 2, 4, 5) and the Fusion Book

A comic title card (flash, camera punch, Bangers title, one line of text) for the beats friends retell. Autoload `Moments` (`moments.gd`), pure rules in `moment_rules.gd`, all text and tuning in `moments.json`.

| Moment | Fires when (every peer, no RPC) | Hook |
|---|---|---|
| `fusion` "SLAP!" | a fusion starts, once per pair; "FIRST EVER!" line and `fusion_discovered` sting the first time this profile sees it | `PowerController.fusion_begin` |
| `fusion_fail` "OOPS!" | unknown high-five combo; names the two players nearest the puff | `PowerController.rpc_fx` (`fusion_fail_vfx`) |
| `wobble` "THE WOBBLE!" | the Big Guy starts to wobble, names the legs (once per run) | `BigGuy.wobbling` setter |
| `vault` | phase CAPER -> GETAWAY (prize lifted); level text in `vault_by_level` | `Game.phase_changed` |
| `planted` "YOU PLANTED THIS!" | run won through the exit the crew planted (`MomentRules.planted_payoff`) | `Game.run_summary_ready` |

Adding a moment: add an entry to `moments.json` (test_moments validates it) and call `Moments.play(&"id", {vars})`.
No RPCs and no synced properties, so no `NetGuard.PROTOCOL` bump. No `Engine.time_scale` freeze on purpose: the host simulation must not stutter.

## Fusion Book
`FusionBook` (`fusion_book.gd`) keeps `{fusion_id: {first_unix, crew[], count}}` under `fusion_book` in the Meta profile (saved to `user://`, skipped under `--test-log`). Each player's own save records the crew as they saw it. No viewer yet: a page on the HQ corkboard (`FusionBook.caption`) is the next step.

## Tests
`tests/test_moments.gd` (rules, data, autoload priority / once, Fusion Book round trip). Scenarios `mo_fusion`, `mo_fail`, `mo_level` (ports 19700-19702, `tests/check_mo_logs.gd`). Screenshots: `tools/shots.sh level_01 out 1600x900 --shots=tools/shots/moments.json` -> `docs/screenshots/features/moment_*.png`.
