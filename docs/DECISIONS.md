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
- **Collapse timer: 90 s for every player count** in the slice. Per-player-count scaling waits for the first playtest; until then docs/levels and progression use 90 s.
- **Player colours by join order: red, gold, blue, green** (host is red). Character models must use these four.
- **Player models: GPT's rigged Meshy crew (2026-12-15, supersedes the earlier codex/crew set).** One rigged model per `color_index` (0 showoff, 1 heavy, 2 menace, 3 professional). The models are single-texture, so outfits are not repainted: the player's canonical colour (red, gold, blue, green) shows as a rim light (`PlayerReadability`) and on the name label. Gear follows the power slots (gauntlets, regalia, Heavy's locs). Gray-box capsule stays as the fallback if a model fails to load. Details: `docs/crew/README.md`.
