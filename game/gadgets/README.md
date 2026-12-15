# Heist gadgets

Reusable, networked gadgets for the capers: the **vault code** (read it here, type it there), **keycards and card
readers**, **smashable display cases**, the **zipline** and the **getaway truck**. They were built for Level 01
"Opening Night" but nothing in them is level specific. You can try every one in `--level=gadget_lab`.

![Overview of the gadget lab](screenshots/overview.jpg)

| Vault code | Keycard | Smash! |
|---|---|---|
| ![](screenshots/monitors.jpg) ![](screenshots/keypad.jpg) | ![](screenshots/keycard.jpg) | ![](screenshots/case_smash.jpg) |
| **Truck** | **Truck leaving** | **Zipline** |
| ![](screenshots/truck.jpg) | ![](screenshots/truck_driving.jpg) | ![](screenshots/zipline.jpg) |

## Hooking them into Level 01 (one line)

In `game/levels/level_01/level_01.gd`, at the end of `_build()` (after `TestWarps.install(self)`):
```gdscript
	Level01Gadgets.install(self) # heist gadgets: vault code, keycards, display cases, zipline + truck (gadgets/README.md)
```
Or run `git apply game/gadgets/level01_hookup.patch`, which is that same line. `level01_gadgets.gd` reads the greybox
markers and does the rest (list below). This PR already updates the `l1_full` scenario (fixed code `--vault-code=472
--pad-entry=472`, and the host boards the truck at 9.5 s), and it passes with the line in and with it out. Tested on
`efd178c`: `l1_full` and `l1_guard` pass with the hookup applied, and so does the full suite without it.

What `Level01Gadgets.install` places (all values are constants at the top of `level01_gadgets.gd`):

| Marker / node in the greybox | Becomes |
|---|---|
| `keypad` k1 (`Switch_k1` is removed) | `CodeKeypad` on the anteroom's east wall, opens `vault_door`. Alarm is capped at 2 like the rest of the level. |
| `code_display` (security office) | `CodeMonitor`, a bank of 3 screens. Readable within 3 m. |
| (no marker) | 2 lockdown TVs (`CodeMonitor.tv_only`) in the lobby and the atrium. They show the new code at alarm 2. |
| `keycard` card_desk | `Keycard` "staff" on the front desk. |
| `card_reader` K1 | `CardReader` on the gallery's north wall, opens `gallery_cases`. |
| `turnstile` connection | `CardReader` beside the turnstile, opens `turnstile`. |
| `Gate_case_shrink`, `Gate_case_stretch` | `DisplayCase` around each, using the greybox glass. Smash = alarm +1. Lever L1 or reader K1 opens both quietly. The case canisters are re-gated on `case_shrink` / `case_stretch`. |
| `escape_plant` zipline (terrace) | `ZiplineRide` from the terrace rail to above Gala Street (`ZIP_END`). |
| `escape_plant` getaway_car (dock alley) | `GetawayCar`: the ice-cream truck drives the street east (`CAR_PATH`, 5 s). |

Arriving by either ride while carrying the Centerpiece logs `extracted` and sets `WON`. The planted escape's walk-in
exit zone stops counting. The long way (gift shop window) still wins as before.

**Not checked by eye in the level yet.** Rotations and wall offsets come from the JSON grid. If a keypad or reader ends
up inside a wall, nudge the constant.

## The gadgets

Every gadget is an `Interactable` (through `Gadget`, `gadget.gd`). The host validates with `try_interact` and owns the
state, then broadcasts with `@rpc("authority", "call_local", "reliable")`. Late joiners get the state from `_sync_to`.
Gates go through `GateLink`, which calls `set_gate_open` / `is_gate_open` on the nearest ancestor that has them. Level01
and GadgetLab both do. Create a gadget with the same node name on every peer (from the level's `_build()`) so RPC paths
match.

| Script | What it does | Signals (host) | Log events |
|---|---|---|---|
| `code_keypad.gd` `CodeKeypad` | Rolls a random `digits` code per run and sends it to every peer. Interact opens `KeypadUI` on the typist's screen: digits by mouse or keyboard, Enter, Backspace, Esc. While it's open, movement and powers are muted. The right code opens `gate_id`. `strikes_for_alarm` (2) wrong codes in a row = alarm +1 and a noise. At `lockdown_alarm` (2) the code changes and goes public. | `unlocked(by)`, `wrong_code(by, alarm_raised)` | `keypad_open`, `pad_opened`, `keypad_submit {result}`, `vault_unlocked`, `vault_code_rotated`, `gate_switch` (same as the old GateSwitch) |
| `code_monitor.gd` `CodeMonitor` | Draws the code of the keypad with the same `lock_id`, but only on the screen of a peer whose own player is within `read_range` (3 m). When the code is public it shows from anywhere. Solo: lingers 15 s after you walk away. `tv_only` = blank until lockdown. `CodeMonitor.known_code(lock_id)` = what this peer has read. | | `code_read {public}` |
| `keycard.gd` `Keycard` | Pick it up and it floats over the holder's head on every screen. A knocked-out holder drops it, and it goes home if the holder disconnects. Doesn't use the carry slot. `Keycard.held_by(tree, peer, id)`. | | `keycard_taken`, `keycard_state`, `keycard_dropped`, `keycard_returned` |
| `card_reader.gd` `CardReader` | Swipe a matching card to open `gate_id` once. Without the card it gives a red buzz. | `opened(by)` | `card_swiped`, `card_denied`, `reader_open` |
| `display_case.gd` `DisplayCase` | Glass case. Smash = alarm +1 (cap `max_alarm`), a `noise_radius` noise, shards, flash, shake. When `listen_gate` opens, the glass slides down quietly. Either way it opens `case_gate`. Uses `glass_node` if given, otherwise builds its own glass. | `smashed(by)` | `case_smashed`, `case_open {loud}` |
| `zipline_ride.gd` `ZiplineRide` | Sagging cable from the anchor to `end_point`. Any number of riders, and the prize rides along. The rider's own peer moves it with a slow start that builds speed. Every peer draws a trolley with sparks and a whirr. The host checks arrival. | `rider_arrived(peer)` | `zip_start`, `zip_landed_local`, `ride_arrived {kind: zipline, ok}` |
| `getaway_car.gd` `GetawayCar` | Ice-cream truck with 4 seats and a jingle. Leaves 3 s after the prize carrier boards, at once when everyone is aboard, or when an occupant interacts again ("floor it"). Drives `path` with eased start and stop. Each occupant's own peer pins it to its seat, and they hop out at the end. | `departed(peers)`, `rider_arrived(peer)` | `car_board`, `car_floor_it`, `car_depart`, `car_arrived`, `car_finished` |

Both rides only work in `GETAWAY` (`need_phase`) with their escape planted (`need_plant` = `zipline` / `car`, "" = no
plant needed).

Helpers: `vault_code_logic.gd` (pure code rules), `ride_path.gd` (pure cable and road math), `gadget_fx.gd` (sounds,
bursts, flashes, pops; does nothing headless), `muted_input.gd` (mutes a player while a panel is open but keeps a test
bot's clock running), `gate_link.gd`, `keypad_ui.gd`.

## Sounds

`game/assets/audio/gadgets/`: 14 original sounds (glass smash, keypad beeps, vault unlock, card swipe, zip hook, whirr
loop, landing, truck jingle loop, horn, engine). They're synthesized by `tools/audio/gadget_sfx.py` (numpy + ffmpeg, CC0,
see the CREDITS.md there). Gadgets play them as positional `AudioStreamPlayer3D`s and don't touch `Sfx`. The alarm itself
still plays through `Game`. Nobody has listened to them yet, so treat them as placeholders that are already in the right
slots.

## Performance

Nothing ticks per frame while idle except cheap checks: monitors at 10 Hz, cases listening at 4 Hz, the keycard bob
(visual only). Meshes are boxes sharing cached materials. Effects are one-shot `GPUParticles3D` (48 quads at most),
freed when they finish, plus short shadowless lights. The truck has 9 meshes and the zipline cable 14 segments.
Everything is skipped in headless runs. This hasn't been measured on the laptop. `tools\run_perf.bat` covers the level
once the hookup is in.

## Tests

- `game/tests/test_gadgets.gd`: code rules (format, seeds, strikes, rotation, solved) and ride math.
- Scenario `gd_four` in `tools/run_tests.sh`: **4 real processes** in `gadget_lab`. The host types a wrong code twice
  (strike, then alarm) and client 3 smashes case A, which together reach lockdown, so the code changes. Client 1 read
  the code at the monitors, picks up the new public one, and opens the vault. Client 2 is refused at the reader, pockets
  the keycard, and opens case B quietly. Then client 1 rides the zipline while clients 2 and 3 and the prize-carrying host
  leave in the truck. 59 checks in `tests/check_gadget_logs.gd`. Run just these with
  `ONLY=gd_ tools/run_tests.sh`.
- Test helpers (only with `--test-log`): `--vault-code=472` forces the code. `--pad-entry=known|472` types the code
  this peer read, or that literal, 0.4 s after the panel opens. `--lab-getaway-at=T` switches the lab to GETAWAY.

Screenshots: `xvfb-run -a godot --path game --rendering-driver opengl3 --resolution 1280x720 -- --host --level=gadget_lab --lab-shot=/abs/dir`
(`tools/lab_shots.gd`), then scale them to 960 px JPEGs.

## Rough edges

- Seated truck riders and zipline riders are moved by their own peer, so on other screens they trail the truck by
  about 100 ms of interpolation.
- The truck has no collision body. You can walk through it.
- Pushing the truck into the alley to plant it (design: 2 players, 6 s) is still the existing `EscapeSpot` interact.
- Keycard: one card per id. The Big Guy's Arms can pick it up and swipe it from inside the suit, because that goes
  through the same interact.
