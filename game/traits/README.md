# Villain Traits + Villain Journal

"Which kind of villain tonight?" Each run the villain rolls 1-3 traits. Players spot weird things in the lair (a mirror, a squeaky toy, a whispering intercom), tick them in a comic notebook, and the team narrows the suspects. Fast and funny: 3 short clues per trait, one tap to tick, one tap to commit. Playing blind is fine; nothing here blocks the heist.

![toast](../../docs/screenshots/traits/traits_toast.png)
![deducing](../../docs/screenshots/traits/traits_journal_deducing.png)
![confirmed](../../docs/screenshots/traits/traits_journal_confirmed.png)

## Files
| File | What |
|---|---|
| `clues.json` | All data: 6 traits (`effects` mirror `modifiers.json` villain_traits), 3 clues each (`id`, `text`, `how_observed`, `confidence`), roll rules (count by heat, contradictions, per-villain forced/excluded). |
| `trait_clues.gd` (`TraitClues`) | Static loader/lookup + `validate()`. |
| `trait_roller.gd` (`TraitRoller`) | Pure seeded `roll(villain_id, heat, seed, count_override=-1)`, `reveal_free(rolled, seed)`. |
| `trait_effects.gd` (`TraitEffects`) | `for_traits(traits) -> Dictionary` of multipliers/flags other systems read. Edits nothing. |
| `journal_state.gd` (`JournalState`) | Host-authoritative shared journal node, RPC-synced, late-join safe. |
| `villain_journal_ui.gd` (`VillainJournalUI`) | CanvasLayer notebook, `J` toggles (frees the mouse while open). |
| `trait_toast.gd` (`TraitToast`) | "NEW CLUE!" / "CONFIRMED!" / "NOPE!" HUD toast. |
| `trait_clue_prop.gd` (`TraitClueProp`) | Optional marker for level props: `notice(peer_id)` reports its clue once. |
| `journal_preview.tscn` | Offline demo (`godot --path game res://traits/journal_preview.tscn`; J, 1/2/3, C, R). |

Test: `game/tests/test_traits.gd` (picked up by `tools/run_tests.sh`).

## Rules and tuning (all in `clues.json`)
- Count by heat: heat 0-1 = 1 trait, 2-3 = 2, 4+ = 3 (`rules.count_by_heat`).
- Contradictions never roll together: Insomniac/Night Owl, Paranoid/Show-off.
- Per villain: Gardener always Pet Lover, Count Mirror always Vain (forced traits count toward N); Madame Minute never Night Owl, The Mime never Paranoid. Everything else is open. Tune freely.
- Clue confidence: high (giveaway, weight 1.0), medium (0.6), low (0.3). Each trait has at least one high clue.
- Deduction (`JournalState.deduction()` -> `candidates` best-first, `eliminated`, `confirmed`, `scores`, `solved`): a trait is eliminated by a manual NOPE, a wrong confirm, a villain exclusion, a contradiction with a confirmed trait or with a trait that has a game-verified high clue, or when all N traits are confirmed. Manual ticks only reorder suspects; they never eliminate (a player can tick the wrong box).
- Wrong "IT'S HIM!" is roasted (`guess_wrong`, toast "NOPE!") and rules the trait out; no penalty beyond that.

## Hooks for the main/level threads (host unless noted)
1. **Run start** (where the villain is chosen, next to the level/run setup):
   `var traits := TraitRoller.roll(villain_id, Game.heat, run_seed)` then add one `JournalState` named `"JournalState"` on every peer (same path) and on the host `journal.setup(villain_id, traits)`. Use the same `traits` array everywhere below (it is host-side truth; clients only learn what they discover). Pass it to `monologue.start(peer_id, villain_id, traits)`.
2. **UI, every peer, once**: `var ui := VillainJournalUI.new(); add_child(ui); ui.bind(journal); var toast := TraitToast.new(); add_child(toast); toast.bind(journal)`. (Uses `Net.get_player_name` for "spotted by" names.)
3. **Informant tip** (pre-lair, once): `journal.reveal_free(TraitRoller.reveal_free(traits, run_seed))`.
4. **Effects**: `var fx := TraitEffects.for_traits(traits)`, read e.g. `fx.detect_mult`, `fx.monologue_immune`, `fx.loot_in_view`, `fx.extra_cameras`, `fx.darkness` (full key list with defaults in `trait_effects.gd`).
5. **Reporting a clue** (host): `journal.report_clue(&"vain", &"mirrors", peer_id)`. Typical trigger: a player enters a small `Area3D` next to the prop, or hears/sees the bark. Or add a `TraitClueProp` and call `notice(peer_id, journal)` from the Area3D `body_entered`. Spawn the prop only when `traits.has(&"vain")`; also spawn (rarely) none of a trait's props when it is not rolled, so clues are honest.
6. **Client UI tick** is already RPC-wired (`request_mark`, `request_confirm`, `request_rule_out`). Late joiners get the snapshot automatically (host `peer_connected` plus a client `_req_snapshot` on ready). No toast spam on the first snapshot.

## Clue -> prop / sound / art needs (see `how_observed` in the json for each)
| Trait | Clue id | Put in the level | Needs GPT art / sfx |
|---|---|---|---|
| paranoid | `extra_cameras` | 6 extra cameras, one in a silly place | none (reuse camera) |
| paranoid | `whisper_intercom` | ceiling speaker barks, hushed | sfx: whispered intercom lines |
| paranoid | `door_locks` | doors with many deadbolts; guards rattle them | prop: chain+deadbolt decal, rattle sfx |
| night_owl | `lights_off` | lights off by default (darkness 0.7) | none |
| night_owl | `night_vision` | goggles on guard heads | prop: goggles mesh |
| night_owl | `pizza_tv` | lair TV loop | TV clip: villain ordering pizza |
| show_off | `loot_centre` | best loot on a pedestal, room centre | prop: velvet cushion + glass case |
| show_off | `spotlight` | spot cone on the trophy | decal: gold star |
| show_off | `fanfare_alarm` | alarm sfx = brass fanfare | sfx: trumpet fanfare |
| pet_lover | `bowl_toy` | food bowl (name tag) + squeaky toy | props: bowl, squeaky toy; squeak sfx |
| pet_lover | `baby_talk` | guard bark set near the pet | barks: "who's a good boy?" |
| pet_lover | `fur_pet_door` | pet flaps, fur decals, treat jars | prop/decals |
| vain | `mirrors` | 12 mirror props | mirror prop/material |
| vain | `hair_tv` | lair TV: villain fixes hair mid-line | TV clip + sparkle sting |
| vain | `portraits` | gilded self-portraits in corridors | 3 portrait paintings |
| insomniac | `monologue_immune` | `monologue.start` is refused (already built) | line: "I have not slept" |
| insomniac | `coffee_mugs` | mug clutter | mug prop |
| insomniac | `rest_sign` | 'REST' crossed out | sign decal |

## Not done / caveats
- Nothing is wired into `main`/levels (rule: only `game/traits/`). The RPC path (`JournalState` over a real host+client) is not covered by an automated multiplayer scenario; the logic behind it (snapshot apply, merge, late join) is unit-tested.
- Journal toggle key is a raw `J` keycode (no InputMap action added). `Player` mouse capture is not touched; the UI just sets the mouse visible while open, so player input is not paused.
- Clue data (`confidence`) is a design guess; adjust after playtests.
