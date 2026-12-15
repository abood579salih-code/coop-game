# CAPERS UI theme

Comic-book look for every menu and the HUD: navy `#0f1a3a`, gold `#f5b800`, red `#e63946`, cream text, chunky outlines and drop shadows, Bangers for shouty titles and Nunito (bold) for everything you have to read fast.

| Main menu | Host / join | Lobby |
|---|---|---|
| ![](screenshots/main_menu.png) | ![](screenshots/host_join.png) | ![](screenshots/lobby.png) |
| **In-heist HUD** | **Pause** | **Results (front page)** |
| ![](screenshots/hud_example.png) | ![](screenshots/pause_menu.png) | ![](screenshots/results.png) |

## What's here
```
ui_theme/
  capers_theme.tres        the Theme (generated, don't hand-edit)
  fonts/                   Bangers + Nunito, each with its OFL licence and copyright notice (see CREDITS.md)
  icons/*.svg              6 powers + empty slot, fusion, alarm, timer, player, crown, ready, loot, package, KO, ping, keycap, logo burst
  shaders/halftone_bg.gdshader   animated halftone menu backdrop
  examples/*.tscn          main_menu, host_join, lobby, hud_example, pause_menu, results
  examples/hud_demo.gd     fake data so the HUD example moves (demo only)
  tools/build_ui_theme.gd  generates the theme + example scenes
  tools/screenshot_examples.gd  renders screenshots/
```
Test: `game/tests/test_ui_theme.gd` (picked up by `tools/run_tests.sh`) loads the theme and every example scene headless.

## Hook it up (3 steps)
1. **Project-wide theme.** Project Settings → GUI → Theme → Custom = `res://ui_theme/capers_theme.tres`, or add to `project.godot`:
   ```
   [gui]
   theme/custom="res://ui_theme/capers_theme.tres"
   theme/custom_font="res://ui_theme/fonts/Nunito-Variable.ttf"
   ```
   Every Button, Label, LineEdit, Panel and ProgressBar in the game (including the current `ui/menu.gd` and `ui/hud.tscn`) picks up the look with no code changes.
2. **Use the type variations** for anything special: set `theme_type_variation` on the node.
   - Labels: `TitleLabel`, `HeaderLabel`, `SubHeaderLabel`, `SubtleLabel`, `HudLabel`, `HudSmallLabel` (outlined, readable over 3D), `BigNumberLabel` (timer), `PromptLabel`, `KeyCap` (key hint chip), `PaperLabel` / `PaperHeadline` / `PaperMasthead` (results newspaper).
   - Buttons: default is gold; `DangerButton` (red), `GhostButton` (outline), `SmallButton`.
   - Panels: `PanelContainer` default (navy, gold border), `HudPanel` (translucent), `PromptPanel` (pill), `SlotPanel` (power slot), `CardPanel` / `EmptyCardPanel` (lobby), `PaperPanel`.
   - Bars: `AlarmBar` (red), `CooldownBar` (sky).
3. **Replace the placeholder screens.** Copy an example scene into `ui/` (or instance it) and connect its buttons. Node names are stable on purpose: `PlayButton`, `HostButton`, `JoinButton`, `StartButton`, `ReadyButton`, `ResumeButton`, `LeaveButton`, `%TimerValue`, `%AlarmBar`, `%FusionPrompt`, `%Slot1Cooldown`, `%Slot2Cooldown`, `Crew1..4`, `Player1..4`. In the HUD example delete `FakeWorld_DeleteMe` and the `hud_demo.gd` script, then drive those nodes from `Game` (phase, `collapse_time_left`, `alarm_level`) and the local `Player` (`power_slots`, `knocked_out`). Power icons are `icons/power_<id>.svg`, so `load("res://ui_theme/icons/power_%s.svg" % id)` works for the 6 slice powers. Player colors match `Mats.PLAYER_COLORS` (red, gold, blue, green): tint `icons/player.svg` with `modulate`.

The HUD is a full-rect `Control` with `mouse_filter = IGNORE`; put it under a `CanvasLayer` in the game scene.

## Change the look
Edit the constants and functions in `tools/build_ui_theme.gd`, then:
```
godot --headless --path game -s res://ui_theme/tools/build_ui_theme.gd
xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 --resolution 1280x720 \
  -s res://ui_theme/tools/screenshot_examples.gd -- --out=$PWD/game/ui_theme/screenshots
```
(Screenshots need a renderer, so no `--headless`. On Windows just run the second command without `xvfb-run`.)

## Notes
- Online pause doesn't stop the game; the pause screen says so with a joke instead of pretending.
- Results is a newspaper front page, matching the design doc's "generated newspaper front page" recap. Headline/awards are placeholder text for the real run recap.
- Icons are simple flat SVGs so GPT/Codex or an artist can redraw them later at the same paths without touching scenes.
