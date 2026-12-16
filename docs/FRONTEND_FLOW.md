# Front-end flow: title, host/join, lobby, loading card, results

Code: `game/frontend/` (self-contained). Entry class: `FrontEndFlow` (`front_end_flow.gd`). Nothing else in the game was edited; main.gd needs the
patch in section 3 (about 25 lines, applies with `git apply`).

## 1. What was decided (mine = branch work in `cinematics/title`, `screens`, `ui_theme`; GPT = PR #21 `codex/capers-screens`)

| Screen | Pick | Why (one line) |
|---|---|---|
| Title | Mine (`cinematics/title/TitleScreen`) | Animated logo sting, press-any-key, no dependency on assets that are not merged; GPT's title is a static menu card over 3D crew models. |
| Host / join | New `HostJoinScreen` (mine, theme look) | Keeps `Menu`'s exact signals/side effects, adds Solo and Orientation Day shortcut, Settings/Controls/Credits; GPT's is nicer art but welded into Menu. |
| Lobby | New `LobbyScreen` (mine) fed from `Net.players` | PR #21's lobby only shows port and a count and needs its main.gd changes; mine has 4 colour slots, names, ready flags, host START, guest READY, 1 to 4 players, offline. GPT's 3D crew lineup is a good later upgrade (section 6). |
| Loading / transition | New `TransitionWipe` + `LoadingCard` | Neither version had one: comic 3-band diagonal wipe (0.42 s round trip) and a "NOW ENTERING" card with target and tip. |
| Win | Mine (`VictoryScreen`, then `NewspaperDebrief`) | Counted loot, stat chips, award cards, newspaper; PR #21's `finale.gd` is a shorter reveal over a skyline. |
| Loss | Mine (`BustedScreen`) | Lineup with stamp and charges; PR #21's `lineup.gd` covers the same ground with less content. |

## 2. Flow

```mermaid
flowchart TD
    BOOT([main.gd _ready / _show_menu]) -->|show_front| TITLE
    TITLE[TITLE\nTitleScreen] -->|PLAY| MENU
    TITLE -->|QUIT| Q([quit_requested])
    MENU[MENU\nHostJoinScreen] -->|BACK| TITLE
    MENU -->|HOST / SOLO / ORIENTATION: host_requested| LOBBY
    MENU -->|JOIN: join_requested| LOBBY
    LOBBY[LOBBY\nLobbyScreen] -->|LEAVE: lobby_left| MENU
    LOBBY -->|host START (everyone ready), begin_level| LOADING
    LOBBY -.->|guest: _rpc_begin from host| LOADING
    LOADING[LOADING\nwipe + LoadingCard\nstart_level_requested] -->|on_level_ready| GAME[IN_GAME\nlevel + HUD]
    GAME -->|Game.phase WON/LOST + results_delay| RESULTS
    RESULTS[RESULTS\nVictory -> Newspaper\nor Busted] -->|continue / BACK TO LOBBY\nlevel_exit_requested| LOBBY
    RESULTS -->|TRY AGAIN, host/solo| LOADING
    GAME -->|pause: Leave heist| MENU
    GAME -->|host dropped| MENU
```

Every arrow between screens runs through `TransitionWipe.wipe_to()` (cover, swap, reveal). The loading card is shown first, then
`start_level_requested` fires (so the blocking level load happens behind the card), then the flow waits for `on_level_ready()`.

Online start is synchronised by four RPCs on the flow node (same node path `/root/Main/FrontEndFlow` on every peer, the node names itself):
guests send `ready`, the host broadcasts the ready list, the host sends `begin(level)`, guests ack when their level exists, the host loads
last (so the player spawner replicates into levels that already exist; 6 s timeout). A guest who joins a heist already running is sent
straight to the loading card.

## 3. Screens: owner and path

| Screen | Class | Path | Signals out |
|---|---|---|---|
| Flow (state machine) | `FrontEndFlow` | `game/frontend/front_end_flow.gd` | `host_requested(name, port)`, `join_requested(name, ip, port)`, `start_level_requested(level_id)`, `level_exit_requested`, `lobby_left`, `quit_requested`, `state_changed` |
| Wipe | `TransitionWipe` | `frontend/transition_wipe.gd` (CanvasLayer 100) | `covered`, `finished`; `wipe_to(callable)`, `cover()`, `reveal()` |
| Title | `TitleScreen` | `cinematics/title/title_screen.tscn` (reused) | `play_pressed`, `settings_pressed`, `credits_pressed`, `quit_pressed` |
| Host / join | `HostJoinScreen` | `frontend/host_join_screen.gd` | `host_requested`, `join_requested`, `back_pressed` (same names as `Menu`) |
| Lobby | `LobbyScreen` | `frontend/lobby_screen.gd` | `start_pressed`, `ready_toggled(on)`, `leave_pressed`; `set_roster(slots, is_host)` |
| Loading card | `LoadingCard` | `frontend/loading_card.gd` + `level_info.gd` (`FeLevels`: names, targets, tips) | none |
| Backdrop | `FeBackdrop` | `frontend/backdrop.gd` (reuses `TitleScreen.Skyline/Searchlights` and the title shader) | none |
| Results | `VictoryScreen`, `NewspaperDebrief`, `BustedScreen` | `game/screens/*` (reused) | `newspaper_pressed`, `continue_pressed`, `retry_pressed`, `lobby_pressed` |

Public methods: `show_front(debug_state="")`, `show_title()`, `show_menu(message="")`, `show_lobby()`, `show_loading(level_id)`, `on_level_ready()`,
`show_results(summary: RunSummary)`, `return_to_lobby()`, `begin_level(level_id)`, `is_front_active()`, `build_roster()`, and
`FrontEndFlow.make_summary(Game.run_summary, level_name) -> RunSummary`. Tunables: `results_delay` (2.0 s, lets the finale cinematic play),
`auto_results`, `min_card_time` (1.6 s). The flow listens to `Game.phase_changed` itself and opens the results screen (not in `hq`).

Lobby rules: roster comes from `Net.players` (host first, colour = `color_index`), ready flags from the flow; the host counts as ready. START is
enabled when every slot is ready (1 player = immediately, so solo and offline work); a guest sees READY instead of START. Offline with no
`Net.players` the lobby shows the local hero.

## 4. WIRING (apply in this order)

**Step 0, prerequisite (2 lines):** `TitleScreen._sfx` still reads `Sfx.BASE` / `Sfx.FILES`, which the new audio system removed, so the whole
title script fails to compile on this branch (also `ui_theme` hookups would fail). Fix: `git apply game/frontend/patches/title_sfx_fix.patch`.
Without it `FrontEndFlow` does not compile either (it references `TitleScreen`).

```diff
--- a/game/cinematics/title/title_screen.gd
+++ b/game/cinematics/title/title_screen.gd
@@ -424,8 +424,7 @@
 func _sfx(id: StringName, vol: float, pitch: float) -> void:
-	if Sfx.available() and ResourceLoader.exists(Sfx.BASE + String(Sfx.FILES.get(id, "none.ogg"))):
-		Sfx.play(id, vol, pitch)
+	Sfx.play(id, vol, pitch)
```

**Step 1, main.gd** (`git apply game/frontend/patches/main_wiring.patch`). Exact unified diff, validated on a scratch copy (`/tmp/wire_test`):

```diff
--- a/game/main.gd
+++ b/game/main.gd
@@ -20,7 +20,7 @@
 
 var _level: Node
 var _hud: Node
-var _menu: Menu
+var _flow: FrontEndFlow ## title, host/join, lobby, loading card, results (game/frontend/, docs/FRONTEND_FLOW.md)
 
 
 func _ready() -> void:
@@ -30,8 +30,17 @@
 	Net.disconnected_from_host.connect(_show_menu)
 	Game.phase_changed.connect(_submit_run)
 	Net.connection_failed.connect(_show_menu)
+	_flow = FrontEndFlow.new()
+	add_child(_flow)
+	_flow.host_requested.connect(_flow_host)
+	_flow.join_requested.connect(_flow_join)
+	_flow.start_level_requested.connect(func(_id: String) -> void: _enter_level()) # Game.level_name is already set
+	_flow.level_exit_requested.connect(_clear)
+	_flow.lobby_left.connect(_show_menu)
+	_flow.quit_requested.connect(_quit)
 	NetGuard.level_required.connect(func(_l: String) -> void:
-		_enter_level()
+		if not _flow.is_front_active(): # in the lobby the host's START brings us into the level
+			_enter_level()
 		NetGuard.level_ready())
 	NetGuard.rejoin_requested.connect(_start_join)
 	if Cli.has("quit-after"):
@@ -102,22 +111,27 @@
 	_hud = HUD_SCENE.instantiate()
 	add_child(_hud)
 	Sfx.music(&"hq" if Game.level_name == "hq" else &"stealth")
+	_flow.on_level_ready()
 
 
 func _show_menu() -> void:
 	_clear()
 	Net.shutdown()
 	Sfx.music(&"menu")
-	_menu = Menu.new()
-	_menu.host_requested.connect(func(n: String, port: int) -> void:
-		Net.local_name = n
-		_menu.queue_free()
-		_start_host(port))
-	_menu.join_requested.connect(func(n: String, ip: String, port: int) -> void:
-		Net.local_name = n
-		_menu.queue_free()
-		_start_join(ip, port))
-	add_child(_menu)
+	_flow.show_front() # title the first time, host/join afterwards; --fe=lobby|loading|results_win... for testing
+
+
+## Front end asked to host / join: the lobby is already showing, the level loads when the host presses START.
+func _flow_host(player_name: String, port: int) -> void:
+	Net.local_name = player_name
+	if Net.host(port) != OK:
+		_flow.show_menu("Could not open port %d. Is another CAPERS already hosting?" % port)
+
+
+func _flow_join(player_name: String, ip: String, port: int) -> void:
+	Net.local_name = player_name
+	if Net.join(ip, port) != OK:
+		_flow.show_menu(NetGuard.last_message)
 
 
 ## Pause menu: "Leave heist".
@@ -126,13 +140,12 @@
 
 
 func _clear() -> void:
-	for n: Node in [_level, _hud, _menu]:
+	for n: Node in [_level, _hud]:
 		if n != null and is_instance_valid(n):
 			remove_child(n) # out of the tree now, so a new level with the same root name keeps its exact node path
 			n.queue_free()
 	_level = null
 	_hud = null
-	_menu = null
 
 
 func _quit() -> void:
```

What each hunk does, by number:
1. `_menu: Menu` becomes `_flow: FrontEndFlow` (the old `Menu` is no longer instantiated).
2. `_ready`: create the flow and connect 6 signals. `host_requested`/`join_requested` call `Net.host`/`Net.join` (the lobby is already on screen);
   `start_level_requested` calls the existing `_enter_level()` (the flow already set `Game.level_name`); `level_exit_requested` calls `_clear()`.
3. `NetGuard.level_required` handler: while the guest is in the front end the level is NOT loaded (the host's START does it), only `NetGuard.level_ready()`
   completes the handshake.
4. `_enter_level()` ends with `_flow.on_level_ready()`. This also covers the old paths (`--host`, `--join`, rejoin after a drop): the flow just hides.
5. `_show_menu()` shows the flow instead of building a `Menu`: title the first time, host/join afterwards (`--no-title` skips the title).
6. `_flow_host` / `_flow_join`: set the name, call `Net.host/join`, and on failure send the player back to the menu with a message.
7. `_clear()` no longer tracks `_menu`.

No changes are needed in `Game.gd`, `Net.gd`, `hud.gd`, `pause_menu.gd` (its "Leave heist" calls `main.leave_heist()` which calls `_show_menu()` and lands on host/join).

**Step 2, verify** (works after steps 0 and 1; scratch-copy results below):
```
godot --headless --path game res://frontend/test_frontend.tscn          # state machine with fake data: PASS (35 checks)
godot --headless --path game res://frontend/test_wiring.tscn -- --no-wipe   # real main.tscn: title -> menu -> host -> lobby -> START -> level -> win -> lobby -> leave: PASS
# online lobby over real ENet (two processes): host sees 2 players, guest READY enables START, both receive start_level_requested
godot --headless --path game res://frontend/net_probe.tscn -- --role=host --port=7911 &
godot --headless --path game res://frontend/net_probe.tscn -- --role=client --port=7911
```

## 5. Starting in a given state (command line, after `--`, needs the wiring)

```
godot --path game                                  # normal: title -> menu -> lobby -> ...
godot --path game -- --no-title                    # start at host/join
godot --path game -- --fe=title|menu|lobby         # force a start state
godot --path game -- --fe=loading --level=level_01 # card, then loads the level
godot --path game -- --fe=results_win              # demo victory + newspaper (results_loss for BUSTED)
godot --path game -- --no-wipe                     # skip the wipe animation (tests)
godot --path game -- --host --level=level_01       # old behaviour: straight into the level, flow hides itself
```
Screenshots (any tree, no wiring needed, writes PNGs): `xvfb-run -a -s "-screen 0 1600x900x24" godot --path game --rendering-driver opengl3 --resolution 1600x900 res://frontend/shoot_frontend.tscn -- --out=/tmp/fe`
(`--only=lobby3,loading,...`). Committed shots: `game/frontend/screenshots/` (title, menu, lobby1/3/4, wipe_mid, loading, win, newspaper, loss, flow_overview).

## 6. PR #21 (`codex/capers-screens`): what becomes unnecessary or must be reconciled

| PR #21 file | Verdict |
|---|---|
| `game/main.gd` (waiting lobby, `_session` RPC, `_launch`, `_waiting`) | Replaced by the wiring above. Do not merge it; take only, if wanted, the `Game.phase` WON/LOST `process_mode = DISABLED` freeze (add inside `_flow` handler or main) and `_hud.exit_requested`. CONFLICTS with step 1: resolve in favour of this patch. |
| `game/ui/menu.gd` (title look, lobby inside Menu, `launch_requested`, `leave_requested`) | Unnecessary: the flow no longer instantiates `Menu`. Keep the file for the `Menu.LEVEL_CHOICES` list the new host/join screen reads (it must keep that constant), or move the list to `FeLevels`. CONFLICTS if the PR rewrites the class: keep `LEVEL_CHOICES`. |
| `game/ui/finale.gd`, `lineup.gd`, `skyline.gd` | Unnecessary (win/loss screens are `game/screens/*`). Safe to drop; `skyline.gd` can stay as art reference. |
| `game/ui/hud.gd` (`exit_requested`) | Optional; the pause menu already leaves through `main.leave_heist()`. |
| `game/player/crew_visual.gd`, `crew_regalia.gd`, `heavy_hair.gd`, `power_gauntlet.gd`, `player.gd`, `assets/models/crew/*.glb`, `tests/test_meshy_crew.gd` | Independent of the flow: merge on their own merits. Follow-up: render these four models in the lobby cards instead of the flat `HeroPortrait` (the lobby already has a slot per colour). |
| `game/tests/screens_check.*`, `docs/screens/*.png` | Keep as reference images; `screens_check` tests the PR's Menu lobby and will fail once Menu is replaced. |

## 7. Known gaps / notes

- Loot value on the victory screen comes from `RunSummary.loot_value` (0 for real runs, `Game.run_summary` has no loot figure yet); the screen then shows its own default text/zero. The newspaper photo (`set_photo`) is not wired.
- Retry/continue: host and solo restart or return to the lobby; guests always go to the lobby (they are pulled into the next level when the host starts).
- The ESC pause menu (ControlsLayer) is also reachable from the front-end screens; harmless ("Leave heist" returns to host/join).
- Mouse capture: the flow only sets `MOUSE_MODE_VISIBLE` on front-end screens; in-game capture is still done by the existing prompt/ping code as before.
- End screens under a `CanvasLayer` are not sized by a parent: the flow calls `set_anchors_and_offsets_preset(PRESET_FULL_RECT)` after adding them (the `game/screens/README.md` hookup snippet misses this and shows a grey backdrop).
- `game/project.godot` shows as modified in git: Godot re-saved/reformatted it when the editor was opened by other tooling; not part of this work.
