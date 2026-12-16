# The Phone Booth

The checkpoint between floors ("bigger on the inside"). A 20 second pause: every player at once picks 1 of 3 perks, and can spend Juice to level a power (L2 = 40, L3 = 90) or take a cursed variant. Ends early when everybody has locked in.

![fresh](../../docs/screenshots/phone_booth/phone_booth_1_fresh.png)
![choosing](../../docs/screenshots/phone_booth/phone_booth_2_choosing.png)
![locked](../../docs/screenshots/phone_booth/phone_booth_3_locked.png)

## Wired into level 01 (2026-12-16)
The booth stands in the 2 m nook east of the atrium stair (marker `phone_booth`, cell [25,17], world (51, 0, 35), door faces north). Why there: it is a dead end off every guard leg (nearest, g4's turn at [24,14], is 6 m away; `test_booth_wiring` asserts >= 3 m), no route or canister needs it, and it is the foot of the stair to the mezzanine, the natural "between floors" spot. Marker comes from `docs/levels/level_01_opening_night.json` (+ the `game/levels/level_01/level_01.json` copy) through `build_level_01.gd`; the prop (`game/art/props/booth_props.gd`, PropFactory kind `phone_booth`), its decor collision box (`DecorCollision.SHAPES`) and a `LightHint_phone_booth` come from `Level01Dresser._phone_booth`.

![booth](../../docs/screenshots/features/phone_booth_booth_door_close.jpg)
![booth in the atrium](../../docs/screenshots/features/phone_booth_booth_atrium_view.jpg)

| File | What |
|---|---|
| `booth_hub.gd` (`BoothHub`) | Created by `Level01._build_phone_booth` on every peer: session + UI + loadout with fixed node names. `host_try_open` (one visit per run; refused during an alarm, outside the CAPER phase, or when the asker is down) collects each hero's powers and Juice and calls `session.open`. Mutes the local hero's input and frees the mouse while the overlay is up. Late joiners get the loadout by `_rpc_sync`. |
| `booth_site.gd` (`PhoneBoothSite`) | The `Interactable` at the marker. Host only; refusals reach the asker as a toast. |
| `booth_loadout.gd` (`BoothLoadout`) | The results of the visit, identical on every peer (the session broadcasts them), plus the pure rules the game asks. |
| `juice_rules.gd` (`JuiceRules`) | There was no Juice currency; Juice is derived from run stats: 40 + 5 per power use (max 10) + 15 per revive given + 20 per fusion. |

**Effects wired** (all host-validated; clients only read): power level 2/3 = cooldown x0.85/x0.70, level 3 also lasts x1.25 (`PowerController`, `PowerBehavior.activate`); cursed power = lasts x1.5, cooldown x0.6, every use reports noise 6 m at the hero (host); `second_wind` cooldowns x0.9; `lucky_sock` holds 1.2x faster (`Player._hold_need_for`); `quirk_polish` skips the next Phase drop / Stretch tangle once per floor; `fusion_flair` failed high-five KO and retry block 30% shorter (the design says "charge time"; there is no charge, so this is the nearest fit); `juice_box` +15 Juice at the next visit; `comfy_shoes` guards hear footsteps x0.8 (`GuardManager._default_targets`); `emergency_wig` disguise suspicion x0.7; `plot_armor` once per floor the first knockout becomes a 3 s stumble (`Player.knock_out`); `cape_clip` once per floor a guard catch tears the cape, no cell, 3 s unseen (`GuardSetup._on_caught`, `Player.guard_blind_left`); **swap powers**: each hero's card row has a SWAP POWERS button per teammate, two heroes who name each other trade power slots, levels and curses at close (`PhoneBoothSession.request_swap` / `swap_pairs`, result field `swapped_with`, `BoothHub._apply_swaps` host side; test `pb_swap`). Once-per-floor charges: `BoothLoadout.consume_floor_charge`.
**Not wired (listed in the offer, stored, no effect yet):** perks that need systems level 01 does not have (`snack_stash` jar timer (ambiguous: the knockout timer is also the recovery timer), `big_pockets`, `tiny_umbrella`, `fan_mail`, `coffee_thermos`, `sticky_notes`, `rubber_duck`, `hand_sanitizer`, `mix_tape`, `power_nap`, `rear_view`, `greedy_gloves`, `lair_map_tattoo`, `evil_twin_hat`, `fame_whisperer` (Fame is per run in Meta, not per hero)), the per-level power params in `powers_upgrades.json` (level effects are generic multipliers, not the named upgrades), the L3 branch, practice fusions (no sandbox in the booth), and the cursed variants' own special rules (only the generic loud/longer/faster-cooldown treatment). Grow's stride noise is not touched by `quirk_polish` (owner side).
Tests: `test_booth_wiring.gd` (unit), `test_decor_collision.gd` (door reachable, no blocked route), scenario `pb_two` (host + client, same loadout on both, cooldown multipliers and cursed noise seen on the host; test flags `--booth-at=S --booth-auto --booth-curse --booth-juice=N`, `check_pb_logs.gd`). `NetGuard.PROTOCOL` is 4 (new RPC nodes).

## Files
| File | What |
|---|---|
| `perk_deck.gd` (`PerkDeck`) | Pure logic. `offer_table(peers, seed, owned) -> {peer: [perk ids]}`: 3 cards each, weighted rarity per card, no duplicates in a hand or across the table (relaxed only if the pool runs dry), never an owned perk, empty pool = empty hands. Peer order does not matter; same seed = same table. |
| `juice_wallet.gd` (`JuiceWallet`) | `spend`, `refund`, `balance`. Never negative; `refund` can only return what was spent this visit. |
| `booth_data.gd` (`BoothData`) | Level costs and cursed variants from the powers JSON. Holds the tuning consts `CURSED_COST`, `MAX_CURSED`. |
| `phone_booth_session.gd` (`PhoneBoothSession`) | Host-authoritative node. `open`, `request_*`, countdown, `closed(results)`. |
| `phone_booth_ui.gd` (`PhoneBoothUI`) | CanvasLayer view (layer 85). Calls only `request_*`; applies nothing. |
| `phone_booth_preview.tscn` | Offline, fake 4 peers. `godot --path game res://phone_booth/phone_booth_preview.tscn` |
| `data/*.json` | Copies of `docs/progression/data/modifiers.json` and `powers_upgrades.json` (res:// cannot reach `docs/`). `test_phone_booth` fails if they drift. Re-copy when the design data changes. |

Test: `game/tests/test_phone_booth.gd` (auto-run by `tools/run_tests.sh`). Covers deck determinism / no dupes / owned / weights / empty pools, wallet rules, session validation and close conditions, results format, and a UI smoke build. No 2-process scenario (the RPC layer is a thin wrapper over the tested host path; see "Not verified").

## Wiring (reference; done by `BoothHub`)
Same node path on every peer, created on all peers before opening.
```gdscript
# on ALL peers, when the floor-clear phase starts (between floors, or after the vault is cleared):
var booth := PhoneBoothSession.new(); booth.name = "PhoneBoothSession"; add_child(booth)
var ui := PhoneBoothUI.new(); add_child(ui); ui.bind(booth)
# HOST only, one line to start it:
booth.open(Net.players.keys(), randi(), {"juice": juice_by_peer, "owned": owned_perks_by_peer, "powers": {peer: {power_id: level}}})
# everyone (or host only) reads the outcome:
var results: Array = await booth.closed   # then apply, e.g. perk_id -> run perks, power_levels -> PowerController, cursed -> swap in cursed variant, juice_left -> wallet
```
`options`: `juice {peer:int}` (default 0), `owned {peer:[perk ids]}`, `powers {peer:{power_id: level 1..3}}` (only these appear in the tune-up panel), `seconds` (default 20).

### Results format (plain JSON types, identical on every peer)
```
[{peer_id: int, perk_id: String ("" if no perk could be offered), power_levels: {power_id: level},
  cursed: [power_id], juice_left: int}]      # one entry per peer, peer_id order
```
`power_levels` is the FINAL level of every held power (not a delta). The session applies nothing; the Juice already spent is gone from `juice_left`.

## Rules and tuning
| Knob | Value | Where |
|---|---|---|
| Countdown | 20 s | `PhoneBoothSession.DEFAULT_SECONDS` / `options.seconds` |
| Close grace after all locked | 0.8 s | `CLOSE_GRACE` |
| Rarity weights per card | common 70, rare 25, legendary 5 | `PerkDeck.RARITY_WEIGHTS` |
| Level costs | 40 / 90 | from the powers JSON |
| Cursed variant | 20 Juice, 1 per visit, refundable until lock-in | `BoothData.CURSED_COST`, `MAX_CURSED` |
| Timeout with no pick | booth auto-takes card 1 | `auto_pick_on_timeout` (false = `perk_id ""`) |

Flow per player: click a card or press 1/2/3 (can change), level / undo / curse / uncurse freely (undo refunds), then Enter or LOCK IT IN. Locked players cannot change anything. A player who disconnects counts as locked. Teammates see ticks ("OK" / "zzz") live.

## Network
Clients call `request_*` which RPC (`any_peer`, reliable) to the host; the host validates (sender id, state, wallet) and broadcasts that peer's public state (`_rpc_state`, `call_local`). Offers are not secret, so every peer gets them in the open payload. Each client counts down locally for display only; the host closes and sends `_rpc_closed` with the results. Offline (`Net.is_online` false) the same code runs as a host-only session.

## Open questions
- L3 branch (a/b) choice is not in the panel yet: `power_levels` stops at 3 with no branch. Needs a small branch picker and a `branches` field in results.
- Should cursed variants cost Juice at all, or be free and even pay out? 20 Juice is a placeholder.
- AFK players: auto-card-1, or nothing? Currently auto.
- Perk stacking and which perks are valid for a run (e.g. `juice_box` is meaningless once owned twice) is the applier's call; the deck only avoids offering owned perks.
- The booth is visually a full-screen overlay; a diegetic "step into the booth" transition is environment work and not done here.
- Players with no powers see an empty tune-up panel (a joke line). Powers panel scrolls if someone holds 3+.

## Not verified
Real 2-process RPC play (host + client over ENet) was not run; only the host path, offline, and the UI screenshots are. Sound cues (`Sfx`) are untested headless.
