# CAPERS controls and interactions

Keyboard and mouse first (Windows), gamepad bindings kept working but not designed for yet.
Owner of this doc: the controls pass. Code for everything marked **done** lives in `game/input/` (see its README).

## 1. The rules every control follows

1. **The screen always tells you the key.** Every prompt reads the live binding (`Bindings.glyph()`), so a rebind
   updates prompts, the slot panels, the pause-menu cheat sheet and the quick-chat list at once.
2. **A press never fails silently.** If a press does nothing, say why in one short line (empty slot, recharging,
   hands full, nothing to drop). A missed aimed power should say "no target" (needs a core change, see 5).
3. **One key, one meaning per context.** Context may change a key (E is "interact" on foot and "Arms" in the suit)
   only when the screen shows the new meaning.
4. **Show it before it costs you.** Anything that punishes (failed high-five knocks both players down, Swap alerts
   guards) is previewed before the press: the high-five prompt names the fusion or warns "you'd both fall over".
5. **Menus never steal a teammate's run.** Pausing does not stop an online game; it only stops *your* input.
6. **Generous timing on the player's side.** Coyote time and jump buffering already exist (0.12 s each, in
   `feel/movement_tuning.tres`); keep every new timing window at least 0.1 s and forgiving.

## 2. Default bindings

| Action | Key | Notes |
|---|---|---|
| Move | W A S D | prompts show the player's own layout (AZERTY shows Z Q S D) |
| Look | Mouse | sensitivity 0.1 to 3.0, invert Y (Controls screen) |
| Jump / mantle | Space | coyote 0.12 s, buffer 0.12 s, variable height |
| Sprint | Shift | hold, or toggle (option) |
| Crouch | Ctrl or C | hold, or toggle (option). Sprint + crouch = slide |
| Interact / revive | E | nearest usable thing in range, shown on screen |
| Fire / Aim | LMB / RMB | hold RMB to tighten the camera |
| Element skill 1 / 2 | Q / R | |
| Peek out of cover | hold RMB (aim) while crouched at cover | camera and body shift toward the open edge, tighter zoom; no peek while sprinting or carrying |
| Canister power 1 / 2 | 1 / 2 | slot panels show the key, icon, READY / ACTIVE / recharge bar |
| Drop power | G | drops the **last used** slot; also leaves the Big Guy suit |
| High-five (fusion) | F | both players within 0.5 s and 2 m |
| Ping | MMB | everyone sees it for 8 s; guards red, items yellow |
| Quick chat | T, then 1 to 6 | six lines, feed on the left + bubble over your head |
| Pause | Esc | fixed |

Checked by `tests/test_controls.gd`: no two actions share a key by default.

## 3. Audit of level 1 and menus (before this pass)

Severity: **P0** blocks play or confuses every new player, **P1** costs runs or causes friction, **P2** polish.

| # | Finding | Sev | Status |
|---|---|---|---|
| A1 | No interact prompt anywhere. `Interactable.prompt` is never shown, so players cannot tell what E does or what is usable. | P0 | **done**: PromptHud shows "[E] Take Stretch", "[E] Pull the lever" |
| A2 | No pause menu. Esc only frees the mouse; any click re-grabs it; no way to leave a heist except closing the game. | P0 | **done**: PauseMenu (Resume, Controls, Graphics, Leave heist, key card) |
| A3 | No rebinding and no controls screen. | P0 | **done**: RebindMenu, swap-on-conflict, per-action Default, Reset all, saved to `user://controls.cfg` |
| A4 | HUD says `[1] Shrink [2] Stretch` but the keys are LMB / RMB. | P1 | **done**: slot panels show the real key; old line hidden at runtime |
| A5 | Ping and quick chat only exist inside the Big Guy suit (Hat / Head). Normal players have no way to point or talk. | P1 | **done**: PingChat for everyone (suit keeps its own) |
| A6 | Fusion is invisible: no hint that F high-fives, which partner fits, or that a wrong match knocks both down. | P1 | **done**: prompt "HIGH-FIVE MOTH together: POCKET ROCKET!" or a warning |
| A7 | Power on cooldown or empty slot: press does nothing, no sound, no text. | P1 | **done**: toast + error sound |
| A8 | Stretch and Swap pick a target in a 37 degree cone with no preview; a miss spends the full cooldown (8 s for Swap) silently. | P1 | preview **done** (target name over their head, crosshair turns yellow). Refund + "no target" = main thread |
| A9 | Doodle needs a doodle wall within 6 m and a pitch above 0.35 rad for a ladder; nothing tells you either. | P1 | **done**: "LMB: doodle a door (look up for a ladder)" when a wall is in reach |
| A10 | Pedestal with both slots full: the prompt just disappears. | P1 | **done**: "[G] Hands full: drop a power to take Grow" |
| A11 | G drops the *last used* slot, easy to drop the wrong one. | P2 | proposed: G tap = last used, hold G then 1/2 picks a slot (main thread) |
| A12 | GateSwitch shows the raw `gate_id` when done ("vault_gate (done)"); EscapeRide default prompt is "Interact". | P2 | EscapeRide **done** ("Ride out"); GateSwitch text = main thread |
| A13 | Knocked-out player: only "KNOCKED OUT - wait for a teammate". | P2 | **done**: names the revive key; "Help, revive me!" chat line |
| A14 | Fusion actor/passenger split is unexplained (only one partner has a button). | P2 | **done**: status line "FUSION POCKET ROCKET with Moth, you fire it: LMB" |
| A15 | Tutorial step 5 (level 00) says "T opens the wheel, mouse picks a line" but the suit chat cycles with repeated T. | P2 | text fix for level 00 owner: "T opens quick chat, 1 to 6 picks a line" |
| A16 | Interact failures on the host only log; the player sees nothing if the host refuses (range lag). | P2 | main thread: send a short reason back |
| A17 | Toggle vs hold for sprint/crouch missing (accessibility). | P2 | **done**: options on the Controls screen |

## 4. Interaction details (as built)

* **Interact pick** is the same as `Player._find_interactable` (nearest in range that can be used), so the prompt
  always names what E will actually do.
* **High-five prompt** appears only when a teammate is inside fusion range and both of you hold at least one
  power. Green = a recipe matches, muted = no recipe (you'd both fall).
* **Aim preview** runs the game's own `PowerBehavior.pick_target` and `DoodleBehavior.find_wall`, so the
  preview and the real result cannot disagree.
* **Ping** ray from the camera (120 m). What it says: GUARD (follows the guard), a teammate's name (follows),
  "STRETCH CANISTER", "PRIZE", or the item's prompt, else HERE. One ping per player, 0.4 s rate limit.
* **Quick chat**: T opens the list, 1 to 6 sends, T or Esc closes, closes itself after 4 s. 0.7 s rate limit.
  Lines: Over here!, Go go go!, Wait for me!, Guard!, High-five me!, Help, revive me!
* **Pause**: holds `InputGate`, so your character stands still and the mouse stays free; the crew keeps playing.

## 5. Changes needed in core files (main thread owns these)

1. `main.gd`, `_ready()`: `add_child(ControlsLayer.new())` (first line). This switches everything above on.
2. `main.gd`: add `func leave_heist() -> void: _show_menu()` (the pause menu calls it; it falls back to
   `_show_menu` today).
3. `ui/menu.gd`: a "Controls" button next to Settings that opens `RebindMenu.new()`.
4. `ui/hud.gd`: delete the `Powers` label and `_power_text()` (PromptHud replaces them; it is hidden at runtime now).
5. `player/player.gd:137`: create `GatedPlayerInput.new()` instead of `PlayerInput.new()` (ControlsLayer swaps it at
   runtime today, this just makes it permanent).
6. `powers/power_controller.gd` + Stretch / Swap / Doodle / Pocket Rocket: on a host-side miss, refund the cooldown
   and tell the owner ("no target") instead of spending 5 to 8 s silently.
7. `fusions/fusion_system.gd`: send the partner a "Moth wants to high-five" cue when one player presses F, so the
   0.5 s window is catchable. Consider widening WINDOW to 0.6 s.
8. `levels/level_01/gate_switch.gd:48`: done text "Gate open" instead of the raw id.
9. `player/player.gd` `_request_interact`: on refusal, RPC a reason back to the owner (PromptHud has `toast()`).
10. Drop: tap G = last used slot (today), hold G + 1/2 = that slot.
11. `tools/run_tests.sh`: add `game/input/tests/run_controls_mp.sh` (4-process ping, chat and pause check).

## 6. Open questions for the person

* Should pressing Esc in a heist ever truly pause when you are playing solo (host with no clients)? Default: no.
* Quick-chat lines are placeholders in the game's voice; the story owner may want to rewrite them.
