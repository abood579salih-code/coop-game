# CAPERS title screen + animated logo

Code-built (no image assets): shader night sky with comic speed rays and halftone, skyline, searchlights, four caped crew silhouettes, and the `CapersLogo` (per-letter Bangers with navy outline, cream rim, red extrusion, gold-to-orange shader fill, a domino mask snapped onto the A, a stamped tagline ribbon).

Sequence: sting (~3.3 s, any key/click skips) -> idle "PRESS ANY KEY" -> menu (any key). Esc in menu goes back to idle.

## Hookup (main.gd)
```gdscript
const TITLE: PackedScene = preload("res://cinematics/title/title_screen.tscn")
# in _show_menu(), before the Menu:
var title := TITLE.instantiate() as TitleScreen
add_child(title)
title.play_pressed.connect(func() -> void: title.queue_free(); <show the Menu as today>)
title.quit_pressed.connect(_quit)
# settings_pressed / credits_pressed: open those screens (title stays underneath)
```
Signals: `play_pressed, settings_pressed, credits_pressed, quit_pressed, intro_finished`.
Nodes: `Stage/Menu/PlayButton, SettingsButton, CreditsButton, QuitButton`, `Stage/Logo`, `Stage/PressAnyKey`.
API: `play_intro()`, `skip_to_idle()`, `enter_menu()`, `leave_menu()`, `autoplay` export. Standalone preview: `godot --path game res://cinematics/title/title_screen.tscn` (quit button quits).

## Logo reuse
```gdscript
var logo := preload("res://cinematics/title/capers_logo.tscn").instantiate() as CapersLogo
add_child(logo); logo.scale_to(640.0); logo.play_intro()   # or logo.set_settled()
```
Design size 1000x450, scales about its centre. `show_tagline`, `idle_enabled`, signals `impact(strength, global_pos)` and `intro_finished`.

## Re-shoot
```
VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path game \
  --rendering-driver vulkan --resolution 1600x900 res://cinematics/title/shoot_title.tscn -- --out=/tmp/title_shots
```
(`--rendering-driver opengl3` is faster.) Frames are timed by scene time. An `ERR_CANT_OPEN` line under xvfb is just the missing audio device.

Sfx are optional (thuds, hover) and skipped if unavailable. No music started here: call `Sfx.music(&"music_menu")` from main if wanted.
