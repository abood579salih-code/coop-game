# CAPERS: Decisions that fill gaps in the design doc

These win over `docs/design/CAPERS_CONTEXT.md` where they differ. Each line is a default chosen so work can start. The person can overrule any of them; mark changes with the date.

## Locked by the person
- Engine: Godot 4 (using 4.8 stable). Online co-op, 1 to 4 players. At least 100 FPS on an RTX 4060 laptop with 32 GB RAM.
- Repo: github.com/abood579salih-code/coop-game.

## Defaults chosen by Claude (2026-12-15), open to change
| # | Gap | Default |
|---|---|---|
| 1 | Camera | Third-person, over-the-shoulder, zoom out when Grown, zoom in when Shrunk. |
| 2 | Platform & input | Windows PC first. Keyboard + mouse and gamepad both supported from day one. |
| 3 | How players connect | Slice: host types a port, others join by IP (LAN or port-forward). Later: Steam lobbies and invites via GodotSteam, so nobody needs IPs. |
| 4 | Voice chat | Several powers (Throw Voice, Shrink pitch, The Mime) need in-game voice. Slice: pings + quick-chat lines only; players use Discord. In-game proximity voice comes in milestone 2, so those powers come then too. |
| 5 | Slice powers (6) | Shrink, Grow, Stretch, Phase, Swap, Doodle. Throw Voice and Possess wait for voice + guard AI. |
| 6 | Slice fusions (3) | Pocket Rocket (Shrink+Stretch), The Big Door (Doodle+Grow), Elevator (Grow+Phase). |
| 7 | How you get powers in the slice | **Changed by the person 2026-12-15:** in level 01, canisters are spread along the route per `docs/levels/level_01_opening_night.json`; only Grow and Phase stay in the vault. (Original default: power canisters on pedestals in the vault room. Walk up, press interact, it fills a free slot (2 slots). Drop with a key.) |
| 8 | How fusion works | "High-five": two players within 2 m both press the high-five key within 0.5 s. If their powers match a recipe, both get the fusion for 20 s. Unknown combos show "???" and a funny fail (both fall over). |
| 9 | The Big Guy controls | Legs: move only, screen is the inside of a suit (dark, with the Hat's ping arrows). Arms: interact/keycards. Head: picks quick-chat lines to guards. Hat: free camera above the crowd, places pings. Suspicion rises when the suit moves while Arms or Head are mid-action, or moves against the Hat's latest ping. Suspicion full = suit falls apart and guards chase. Works with 2 to 4 players (roles merge when fewer). |
| 10 | Guards (slice) | Patrol paths and a vision cone. Seeing a hero raises alarm. Caught heroes go to a cell; a teammate opens it. Display jar + pets come later. |
| 11 | Ride In (slice) | No car yet. A short street on foot outside the lair. Plant ONE of two escapes: a rooftop zipline or a parked getaway car. |
| 12 | Getaway (slice) | Grabbing the vault prize starts a 90 s collapse. Floors fall in a scripted order. The planted escape is the fast way out; without it there's a long, hard route. Heromobile driving is milestone 2. |
| 13 | Art | Gray-box in the slice. Stylized low-poly comic look later; models made by GPT/Codex through `gpt-tasks/`. |
| 14 | Downed state | Slice: knocked out for 10 s or until a teammate revives. Jar + pets later. |
| 15 | Name | CAPERS stays the working title. |

## Answered by the person (2026-12-15)
- No Steam release planned. Play with friends by direct join; if port forwarding is a pain, use a free LAN-over-internet tool (e.g. Tailscale) instead of Steam.
- In-game voice is not a must for now (Discord is fine).
- Keyboard + mouse is the main input. Gamepad bindings stay but get no polish time.

## Canonical numbers (2026-12-15, these win over any other doc)
- **Stretch reach: 12 m** (as built and tested). Level and progression docs that say 8 m or 8.3 m should use 12 m as the max grab range.
- **Collapse timer: 90 s default; level 01 = 48 s after the 2026-12-16 playtest (solo long way leaves ~10 s)**. Read from `difficulty.collapse_seconds` in the level JSON; floor-fall times scale by 48/90. Per-player-count scaling is still open.
- **Player colours by join order: red, gold, blue, green** (host is red). Character models must use these four.
- **Player models: GPT's rigged Meshy crew (2026-12-15, supersedes the earlier codex/crew set).** One rigged model per `color_index` (0 showoff, 1 heavy, 2 menace, 3 professional). The models are single-texture, so outfits are not repainted: the player's canonical colour (red, gold, blue, green) shows as a rim light (`PlayerReadability`) and on the name label. Gear follows the power slots (gauntlets, regalia, Heavy's locs). Gray-box capsule stays as the fallback if a model fails to load. Details: `docs/crew/README.md`.

## Downed heroes, jar, Monologue and cells (2026-12-16, level 01)
- **A guard CATCH goes to the holding cell, never the jar.** Since level 01 has cells, `GuardSetup._on_caught` starts THE MONOLOGUE first (the caught hero stands on stage while the villain rants; guards within 20 m of the stage cannot see heroes; a teammate at a lair TV `MonologueRescueProp` frees them). When his patience runs out, or the villain is Insomniac / another monologue is running, the outcome is `send_to_cell` (alarm floor rises as before). Levels without cells keep `knock_out()` as the outcome.
- **A KNOCKOUT (laser, fall out of the map, failed high five, collapse) puts the hero in the display jar** (`JarSystem` reacts to `knocked_out_changed`). Smashing the jar (hold interact 1.5 s) or the old revive (2 s hold) both end in `Player.revive()`; the 10 s knockout timeout also frees the jar. The 10 s `KNOCKOUT_TIME` is unchanged for now (the jar README suggests 25 s; decide after a playtest).
- **BUSTED counts jarred heroes as down.** A jarred hero is still `knocked_out`, and `Level01._check_busted` reads that flag, so the rule (all heroes caged or knocked out for 2 s) is unchanged. Pets are not in the `players` group, so they never count and guards never see them.
- **Story intercom vs Monologue.** The story layer keeps its one-line captions on a catch (the opener and the "go open that cell" hint, `story_monologue` log event). The interactive Monologue stage then takes over with its own pick-a-flattery loop. They are different channels (captions vs stage UI), not a duplicate rant.
- **Awards and traits feed the existing summary.** `Level01` builds one `RunStats` (watcher attached), runs `AwardsShow.host_run` at WON/LOST, and writes `awards`, `traits` and `players` into `Game.stats`; `Game.build_summary` returns them and `main.gd _submit_run` builds the HQ report from `Game.run_summary` (no second set of counters). `alarms` in the report is now the run's highest alarm level, not the level at the moment it ended.
- **Phone Booth is wired into level 01** (2026-12-16): a booth in the atrium stair nook, once per run while the alarm is calm. Juice is derived from run stats (`game/phone_booth/juice_rules.gd`). See `game/phone_booth/README.md`.
- `NetGuard.PROTOCOL` is 4 (Phone Booth RPC nodes on level 01).
