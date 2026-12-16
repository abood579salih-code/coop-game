# game/input: controls, prompts, pause, ping and quick chat

Design and audit: `docs/design/CONTROLS.md`.

## Hook-up (one line)

In `main.gd` `_ready()`, first line:

```gdscript
add_child(ControlsLayer.new())
```

That applies saved key bindings, shows the prompts, enables ping and quick chat, opens the pause menu on Esc in a
heist, and swaps the local player's `PlayerInput` for `GatedPlayerInput`. Nothing else is required. The other
core-file changes in CONTROLS.md section 5 are clean-ups and gameplay fixes.

## Files

| File | What |
|---|---|
| `bindings.gd` | `Bindings`: rebindable action list, key names (`glyph("interact")` = "E"), rebind with swap, save/load `user://controls.cfg`, hold/toggle options |
| `input_gate.gd` | `InputGate.hold(reason)` / `release(reason)`: while held, the local player gets no input |
| `gated_player_input.gd` | `GatedPlayerInput extends PlayerInput`: respects the gate, toggle sprint/crouch |
| `prompt_hud.gd` | `PromptHud`: interact prompt, high-five hint, power slots with keys, aim preview, "why nothing happened" toasts |
| `ping_chat.gd` | `PingChat`: MMB ping and T quick chat for everyone, RPC to all peers |
| `pause_menu.gd` | `PauseMenu`: Resume, Controls, Graphics, Leave heist, live key cheat sheet |
| `rebind_menu.gd` | `RebindMenu`: the Controls screen (also usable from the main menu) |
| `controls_layer.gd` | `ControlsLayer`: puts it all together; named "Controls" so RPC paths match on every peer |
| `controls_selftest.gd` | test helper for `--controls-selftest` (only with `--test-log`) |

Any script can show a short message with `ControlsLayer` → `prompts.toast("text")`.

## Tests

* `godot --headless --path game -s res://tests/test_controls.gd` (also run by `tools/run_tests.sh`): bindings,
  swap, reserved keys, save/load, gate, toggle crouch, Controls screen.
* `game/input/tests/run_controls_mp.sh [level]`: 4 processes (host with real input + 3 bots). Every peer must see
  every ping and chat line; pause must hold input and release it. Skips until main.gd has the hook-up line.
