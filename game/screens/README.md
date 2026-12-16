# End-of-run screens

Three full-screen scenes plus one data object. All scale cleanly at 1280x720, 1920x1080, 2560x1440 (a 16:9 stage is fitted into any window; text is re-sized rather than stretched, so it stays sharp). Click on empty screen skips the animation (`skip_to_end()`).

| Scene | Class | What |
|---|---|---|
| `busted_screen.tscn` | `BustedScreen` | Police lineup of the crew (mugshots, height lines, name placards, a funny charge each). Giant red ink stamp slams on with shake, flash and splatter: "BUSTED!" (caught) or "FLATTENED!" (collapse). |
| `victory_screen.tscn` | `VictoryScreen` | "CAPER COMPLETE!" starburst, gold rays, loot counting up digit by digit, stat chips, crew award cards, falling confetti and banknotes, READ ALL ABOUT IT button. |
| `newspaper_debrief.tscn` | `NewspaperDebrief` | THE DAILY CAPER front page spins in from far away and lands with a thud. Generated headline (24 templates), sub-headline, 2 text columns, halftone press photo, crew report card, classifieds, weather. |
| `run_summary.gd` | `RunSummary` | The data all three take. |

## Hookups
```gdscript
# loss (Game.phase_changed -> Game.Phase.LOST)
var s := BustedScreen.new(); add_child(s); s.show_summary(summary)
s.retry_pressed.connect(_on_retry); s.lobby_pressed.connect(_on_lobby)

# win (Game.Phase.WON)
var v := VictoryScreen.new(); add_child(v); v.show_summary(summary)
v.newspaper_pressed.connect(func():
    v.queue_free()
    var n := NewspaperDebrief.new(); add_child(n); n.show_summary(summary)
    n.continue_pressed.connect(_on_continue))
```
(or `load("res://screens/busted_screen.tscn").instantiate()`.) Add them under a CanvasLayer; they fill their parent rect.
Optional real photo: `n.set_photo(viewport_screenshot_texture)` (cropped to the box, printed in sepia halftone). Call after `show_summary`.

## RunSummary fields
`won: bool`, `loss_reason: "caught"|"collapse"`, `level_id: int` (1 Collector, 2 Madame Minute, 3 Leviathan, 4 Gardener, 5 Count Mirror), `villain_name` and `loot_name` (empty = from level), `loot_value: int`, `time_left: float`, `alarms`, `knockouts`, `fusions: int`, `seed: int` (0 = derived), `players: Array[Dictionary]` with `name`, `color` ("red"/"gold"/"blue"/"green", a Color or an index), `callsign`, stats `alarms knockouts carried fusions powers_used idle_seconds distance`, optional overrides `award award_stat charge`. Missing awards/charges are generated (`ensure_awards()`, called for you). `RunSummary.demo(won, players=4, level=1, reason="caught")` gives fake data. 1 to 4 players supported.

## Nodes and signals
BustedScreen: `RetryButton`, `LobbyButton`, signals `retry_pressed`, `lobby_pressed`. VictoryScreen: `NewspaperButton`, signal `newspaper_pressed`. NewspaperDebrief: `ContinueButton`, signal `continue_pressed`. All: `animation_finished`, `show_summary()`, `skip_to_end()`. Headline generator: `NewspaperDebrief.generate_headline(summary)` (static, returns `{headline, sub}`).

## Standalone preview
`godot --path game res://screens/busted_screen.tscn` (also victory_screen, newspaper_debrief) shows demo data when it is the root scene.

## Re-shoot
```
xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 res://screens/shoot_screens.tscn -- --out=/tmp/screen_shots
```
Options after `--`: `--only=busted|victory|newspaper`, `--players=1..4`, `--variants`, `--scales`, `--size=WxH`, `--photos`. Each screen gives `<name>_mid.png` (mid-animation) and `<name>.png` (final).

Sounds go through `Sfx.play` (no-op headless / if a clip is missing). Fonts: Liberation Serif (SIL OFL, `fonts/OFL-LiberationSerif.txt`) for the newspaper body, plus the project's Bangers and Nunito.
