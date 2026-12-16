# Objectives (stream B)

`Objectives` (`objectives.gd`) is the contract the HUD reads: `primary_text`, `primary_target` (Node3D), `optional`
`{id: {text, done}}`, `hint_action` + `hint_words` (+ `hint_is_done`), signals `changed`, `hint_changed`,
`primary_completed(old)`, `hint_done(action)`. Writers: `set_primary`, `set_optional`, `remove_optional`, `clear_optionals`,
`hint`, `finish_hint`, `clear_hint`. Every peer derives the same lines locally from replicated state; every change also
logs `Log.event("objective", {primary, target})` (tests follow these).

| Script | What |
|---|---|
| `caper_objectives.gd` `CaperObjectives` | The level 01 table (UX_DIRECTION section 4) from `Game.phase`, `Game.planted_escape`, gate state, the local hero's power slots, `VaultPrize.carrier`, knocked-out mates, plus marker groups. Also first-use hint chips (sprint, ping, each power, quick chat, switches). `CaperObjectives.attach(level)` at the end of `_build` |
| `onboarding.gd` `Onboarding` | first-launch flags in `user://onboarding.cfg` (menu card, cold open) |
| `objective_bot.gd` | test bot that plays from the goal line, waypoint and hint chip only (`--follow-objectives`, needs `--test-log`) |
| `tests/` | `run_objective_tests.sh`, `check_objective_logs.gd`, `unit_objectives.tscn` |

Level 01 lines: RIDE_IN "Plant your getaway" (nearest `escape_plant`) then "Find a way inside" (front door); CAPER "Take back
a power" (free canister) then "Find the vault code" (code monitors) then "Open the vault" (keypad) then "Steal the Centerpiece";
GETAWAY "Get out before the lair comes down" (planted exit zone, else the long way; teammates point at the carrier);
"Revive <name>" overrides while a mate is down; WON "Caper complete!". Optional: free crew (when someone is caged), all six
powers (n/6), open the display cases, discover a fusion (two at a time, done lines linger 2 s).
