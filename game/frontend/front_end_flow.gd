class_name FrontEndFlow
extends Node
## CAPERS front end: TITLE -> MENU (host/join) -> LOBBY -> LOADING -> IN_GAME -> RESULTS -> back to LOBBY (or MENU).
## One node, added by main.gd as a child named "FrontEndFlow" (the name must be the same on every peer: it carries four
## tiny RPCs for ready state and the synchronized "start the heist"). It owns the screens, the comic wipe between them and the
## lobby roster (Net.players + ready flags). It does NOT start the network or load levels: it asks main.gd through signals.
## Full wiring and the flowchart: docs/FRONTEND_FLOW.md.

signal host_requested(player_name: String, port: int)   ## HOST/SOLO pressed: main calls Net.host(port)
signal join_requested(player_name: String, ip: String, port: int) ## JOIN pressed: main calls Net.join(ip, port)
signal start_level_requested(level_id: String)  ## the loading card is up: main loads the level (Game.level_name is set), then calls on_level_ready()
signal level_exit_requested                     ## results are over: main frees the level and HUD (the network stays up)
signal lobby_left                               ## LEAVE pressed in the lobby: main shuts the network down and shows the menu
signal quit_requested                           ## QUIT pressed on the title
signal state_changed(new_state: int)

enum State { IDLE, TITLE, MENU, LOBBY, LOADING, IN_GAME, RESULTS }

const ACK_TIMEOUT: float = 6.0
const LOAD_TIMEOUT: float = 20.0

var state: State = State.IDLE
var wipe: TransitionWipe
var screen: Control ## the screen on show right now (null while in game)
## Seconds between the run ending and the results screen (lets the finale cinematic play).
var results_delay: float = 2.0
var auto_results: bool = true
var min_card_time: float = 1.6 ## the loading card stays at least this long so the tip can be read
## Tests / screenshots: when not empty the lobby shows these slots instead of Net.players.
var roster_override: Array = []
var title_seen: bool = false
var port: int = Net.DEFAULT_PORT

var _layer: CanvasLayer
var _ready_ids: Dictionary = {}
var _acks: Dictionary = {}
var _in_transition: bool = false
var _loaded: bool = false
var _results_pending: bool = false
var _card: LoadingCard
signal _transition_done
signal _level_ready_sig
signal _ack_received


func _init() -> void:
	name = "FrontEndFlow" # same path on every peer, RPCs depend on it


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 50
	_layer.name = "Screens"
	add_child(_layer)
	wipe = TransitionWipe.new()
	wipe.instant = Cli.has("no-wipe")
	add_child(wipe)
	Net.player_joined.connect(_on_player_joined)
	Net.player_left.connect(_on_player_left)
	Net.connected_to_host.connect(_refresh_lobby)
	Game.phase_changed.connect(_on_phase_changed)


# ------------------------------------------------------------------ public API

## Boot / back-to-front-end entry: title the first time, menu afterwards. `debug_state` (or --fe=NAME on the command line):
## title, menu, lobby, loading, results_win, results_loss. --no-title skips the title.
func show_front(debug_state: String = "") -> void:
	var st: String = debug_state if debug_state != "" else Cli.get_value("fe", "")
	match st:
		"title": await show_title()
		"menu": await show_menu()
		"lobby": await show_lobby()
		"loading": await show_loading(Game.level_name)
		"results_win": await show_results(RunSummary.demo(true, maxi(1, Net.players.size()), FeLevels.summary_level(Game.level_name)))
		"results_loss": await show_results(RunSummary.demo(false, maxi(1, Net.players.size()), FeLevels.summary_level(Game.level_name)))
		_:
			if title_seen or Cli.has("no-title"):
				await show_menu()
			else:
				await show_title()


func show_title() -> void:
	var first: bool = state == State.IDLE
	await _go(State.TITLE, func() -> Control:
		var t: TitleScreen = (load("res://cinematics/title/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
		t.play_pressed.connect(func() -> void: show_menu())
		t.settings_pressed.connect(func() -> void: _overlay(SettingsMenu.new(), t))
		t.credits_pressed.connect(func() -> void: _overlay(Credits.new(), t))
		t.quit_pressed.connect(func() -> void: quit_requested.emit())
		if title_seen:
			t.autoplay = false
		return t, not first)
	title_seen = true
	if screen is TitleScreen and (screen as TitleScreen).state == TitleScreen.State.INTRO and not (screen as TitleScreen).autoplay:
		(screen as TitleScreen).skip_to_idle()


func show_menu(message: String = "") -> void:
	var from_title: bool = state == State.TITLE
	await _go(State.MENU, func() -> Control:
		var m: HostJoinScreen = HostJoinScreen.new()
		m.host_requested.connect(_on_host_pressed)
		m.join_requested.connect(_on_join_pressed)
		m.back_pressed.connect(func() -> void: show_title())
		return m)
	if message != "" and screen is HostJoinScreen:
		(screen as HostJoinScreen).show_message(message)
	_ready_ids.clear()
	_reset_game_state() # no run is in progress any more
	title_seen = title_seen or from_title


func show_lobby() -> void:
	await _go(State.LOBBY, func() -> Control:
		var l: LobbyScreen = LobbyScreen.new()
		l.start_pressed.connect(_on_start_pressed)
		l.ready_toggled.connect(_on_ready_toggled)
		l.leave_pressed.connect(func() -> void:
			_ready_ids.clear()
			lobby_left.emit())
		return l)
	_refresh_lobby()


## The comic wipe, then the "NOW ENTERING" card; the level is requested once the card is on screen and the
## scene reports back with on_level_ready().
func show_loading(level_id: String) -> void:
	Game.level_name = level_id
	_loaded = false
	_results_pending = false
	_card = null
	await _go(State.LOADING, func() -> Control:
		var c: LoadingCard = LoadingCard.new().setup(level_id, _crew_colors())
		_card = c
		return c)
	var shown_at: int = Time.get_ticks_msec()
	await get_tree().process_frame
	await get_tree().process_frame # the card must be drawn before the (blocking) level load starts
	if Net.is_host():
		await _wait_for_acks()
	if state != State.LOADING:
		return
	start_level_requested.emit(level_id)
	if not _loaded:
		get_tree().create_timer(LOAD_TIMEOUT).timeout.connect(func() -> void:
			if not _loaded:
				_loaded = true
				_level_ready_sig.emit())
		await _level_ready_sig
	var held: float = float(Time.get_ticks_msec() - shown_at) / 1000.0
	if is_instance_valid(_card):
		_card.set_loaded()
	if held < min_card_time:
		await get_tree().create_timer(min_card_time - held).timeout
	await get_tree().create_timer(0.2).timeout
	await _go(State.IN_GAME, func() -> Control: return null)


## main.gd calls this at the end of _enter_level(): once the level and HUD exist.
func on_level_ready() -> void:
	if state == State.LOADING:
		_loaded = true
		_level_ready_sig.emit()
		if Net.is_online and not Net.is_host() and multiplayer.get_peers().has(1): # only the lobby handshake needs the ack
			_rpc_loaded.rpc_id(1)
	elif state != State.IN_GAME:
		# level entered without the flow (--host / --join command line, rejoin after a drop): just get out of the way
		_set_screen(null)
		_set_state(State.IN_GAME)


func show_results(summary: RunSummary) -> void:
	_results_pending = false
	await _go(State.RESULTS, func() -> Control:
		if summary.won:
			var v: VictoryScreen = VictoryScreen.new()
			v.newspaper_pressed.connect(func() -> void: _show_newspaper(summary))
			_show_when_in_tree(v, summary)
			return v
		var b: BustedScreen = BustedScreen.new()
		b.retry_pressed.connect(func() -> void: _after_results(true))
		b.lobby_pressed.connect(func() -> void: _after_results(false))
		_show_when_in_tree(b, summary)
		return b)


## Frees the level (via level_exit_requested), resets the run state and shows the lobby again.
func return_to_lobby() -> void:
	_ready_ids.clear()
	_broadcast_lobby_state()
	await _go(State.LOBBY, func() -> Control:
		level_exit_requested.emit()
		_reset_game_state()
		var l: LobbyScreen = LobbyScreen.new()
		l.start_pressed.connect(_on_start_pressed)
		l.ready_toggled.connect(_on_ready_toggled)
		l.leave_pressed.connect(func() -> void: lobby_left.emit())
		return l)
	_refresh_lobby()


## Host (or offline): start the heist for everyone. Guests get _rpc_begin and show the same card.
func begin_level(level_id: String) -> void:
	if Net.is_online and not Net.is_host():
		return
	_acks.clear()
	Game.level_name = level_id
	_reset_game_state()
	if Net.is_host():
		_rpc_begin.rpc(level_id)
	await show_loading(level_id)


func is_front_active() -> bool:
	return state in [State.TITLE, State.MENU, State.LOBBY]


## Lobby view model from Net (+ ready flags). Offline: just the local hero.
func build_roster() -> Array:
	if not roster_override.is_empty():
		return roster_override
	var out: Array = []
	if Net.players.is_empty():
		if not Net.is_online:
			out.append({"id": 1, "name": Net.local_name, "color_index": 0, "ready": true, "is_host": true, "is_local": true})
		return out
	var ids: Array = Net.players.keys()
	ids.sort()
	var me: int = Net.local_id()
	for id: int in ids:
		var info: Dictionary = Net.players[id]
		out.append({"id": id, "name": String(info.get("name", "?")), "color_index": int(info.get("color_index", 0)),
			"ready": _ready_ids.has(id) or id == 1, "is_host": id == 1, "is_local": id == me})
	return out


## Converts Game.run_summary (a Dictionary built by the host) to the RunSummary the screens take.
static func make_summary(d: Dictionary, level_name: String) -> RunSummary:
	var s: RunSummary = RunSummary.new()
	var result: String = String(d.get("result", "won" if Game.phase == Game.Phase.WON else "busted"))
	s.won = result == "won"
	s.loss_reason = "collapse" if result == "collapsed" else "caught"
	s.level_id = FeLevels.summary_level(level_name)
	s.time_left = float(d.get("collapse_left_s", 0.0))
	s.alarms = int(d.get("max_alarm", Game.max_alarm))
	s.knockouts = int(d.get("caught", 0))
	s.fusions = int(d.get("fusions", 0))
	var awards: Array = d.get("awards", []) as Array
	var src: Array = d.get("players", []) as Array
	if src.is_empty():
		for id: int in Net.players:
			src.append({"name": Net.players[id].get("name", "?")})
		if src.is_empty():
			src.append({"name": Net.local_name})
	for i: int in src.size():
		var p: Dictionary = src[i] as Dictionary
		var pname: String = String(p.get("name", "Player %d" % (i + 1)))
		var entry: Dictionary = {"name": pname, "color": _color_index_of(pname, i)}
		for a: Variant in awards:
			if a is Dictionary and String((a as Dictionary).get("name", "")) == pname:
				entry["award"] = String((a as Dictionary).get("title", ""))
				break
		s.players.append(entry)
	return s


# ------------------------------------------------------------------ internals

func _go(next: State, build: Callable, animate: bool = true) -> void:
	while _in_transition:
		await _transition_done
	_in_transition = true
	var swap: Callable = func() -> void:
		_set_screen(build.call() as Control)
		_set_state(next)
		if next in [State.TITLE, State.MENU, State.LOBBY]:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if animate and state != State.IDLE:
		await wipe.wipe_to(swap)
	else:
		swap.call()
	_in_transition = false
	_transition_done.emit()


func _set_screen(s: Control) -> void:
	if screen != null and is_instance_valid(screen):
		_layer.remove_child(screen)
		screen.queue_free()
	screen = s
	if s != null:
		_layer.add_child(s)
		# a Control straight under a CanvasLayer is not resized by a parent: give it the viewport rect explicitly
		s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _set_state(s: State) -> void:
	if state != s:
		state = s
		state_changed.emit(int(s))


func _overlay(n: Control, parent: Control) -> void:
	n.name = "Overlay"
	parent.add_child(n)


func _on_host_pressed(player_name: String, p: int) -> void:
	Net.local_name = player_name
	port = p
	_ready_ids.clear()
	host_requested.emit(player_name, p)
	show_lobby()


func _on_join_pressed(player_name: String, ip: String, p: int) -> void:
	Net.local_name = player_name
	port = p
	_ready_ids.clear()
	join_requested.emit(player_name, ip, p)
	show_lobby()


func _on_start_pressed() -> void:
	begin_level(Game.level_name)


func _on_ready_toggled(on: bool) -> void:
	if Net.is_online and not Net.is_host():
		_rpc_set_ready.rpc_id(1, on)


func _on_player_joined(id: int, _info: Dictionary) -> void:
	_refresh_lobby()
	if Net.is_host() and id != 1:
		_send_lobby_state(id)


func _on_player_left(id: int) -> void:
	_ready_ids.erase(id)
	_acks.erase(id)
	_ack_received.emit()
	_refresh_lobby()
	if Net.is_host():
		_broadcast_lobby_state()


func _refresh_lobby() -> void:
	if state != State.LOBBY or not screen is LobbyScreen:
		return
	var l: LobbyScreen = screen as LobbyScreen
	var host: bool = not Net.is_online or Net.is_host()
	l.set_level(Game.level_name)
	l.set_info(_lobby_info())
	l.set_roster(build_roster(), host)


func _lobby_info() -> String:
	if not roster_override.is_empty():
		return "Hosting on %s : %d" % [_best_ip(), port]
	if not Net.is_online:
		return "Offline. Solo heist."
	if Net.is_host():
		return "Hosting on %s : %d" % [_best_ip(), port]
	if Net.players.is_empty():
		return NetGuard.last_message if NetGuard.last_message != "" else "Connecting..."
	return "Connected to %s : %d" % [NetGuard.last_ip, NetGuard.last_port]


## A LAN / Tailscale address friends can type in; falls back to 127.0.0.1.
static func _best_ip() -> String:
	var best: String = "127.0.0.1"
	var rank: int = -1
	for a: String in IP.get_local_addresses():
		if a.count(".") != 3 or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		var r: int = 3 if a.begins_with("100.") else (2 if a.begins_with("192.168.") else (1 if a.begins_with("10.") else 0))
		if r > rank:
			rank = r
			best = a
	return best


func _crew_colors() -> Array[Color]:
	var out: Array[Color] = []
	for s: Variant in build_roster():
		out.append(RunSummary.color_of({"color": int((s as Dictionary).get("color_index", 0))}, out.size()))
	return out


static func _color_index_of(player_name: String, fallback: int) -> int:
	for id: int in Net.players:
		if String(Net.players[id].get("name", "")) == player_name:
			return int(Net.players[id].get("color_index", fallback))
	return fallback


func _reset_game_state() -> void:
	Game.phase = Game.Phase.RIDE_IN
	Game.alarm_level = 0
	Game.planted_escape = ""
	Game.collapse_time_left = 0.0


func _on_phase_changed(p: Game.Phase) -> void:
	if not auto_results or (p != Game.Phase.WON and p != Game.Phase.LOST) or _results_pending:
		return
	if Game.level_name == "hq" or not state in [State.IN_GAME, State.IDLE]:
		return
	_results_pending = true
	await get_tree().create_timer(results_delay).timeout
	if not _results_pending or not state in [State.IN_GAME, State.IDLE]:
		return
	await show_results(make_summary(Game.run_summary, Game.level_name))


func _show_newspaper(summary: RunSummary) -> void:
	await _go(State.RESULTS, func() -> Control:
		var n: NewspaperDebrief = NewspaperDebrief.new()
		n.continue_pressed.connect(func() -> void: _after_results(false))
		_show_when_in_tree(n, summary)
		return n)


## The end screens size themselves from their parent rect: give them one frame in the tree first.
func _show_when_in_tree(s: EndScreenBase, summary: RunSummary) -> void:
	await get_tree().process_frame
	if is_instance_valid(s) and s.is_inside_tree():
		s.show_summary(summary)


## Retry (host or offline) restarts the level straight away; everyone else goes back to the lobby.
func _after_results(retry: bool) -> void:
	if retry and (not Net.is_online or Net.is_host()):
		begin_level(Game.level_name)
	else:
		return_to_lobby()


# ------------------------------------------------------------------ RPCs (host authority)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_ready(on: bool) -> void:
	if not multiplayer.is_server():
		return
	var id: int = multiplayer.get_remote_sender_id()
	if on:
		_ready_ids[id] = true
	else:
		_ready_ids.erase(id)
	_broadcast_lobby_state()
	_refresh_lobby()


func _broadcast_lobby_state() -> void:
	if Net.is_host():
		_rpc_lobby_state.rpc(_ready_ids.keys(), _host_in_game(), Game.level_name)


func _send_lobby_state(id: int) -> void:
	_rpc_lobby_state.rpc_id(id, _ready_ids.keys(), _host_in_game(), Game.level_name)


func _host_in_game() -> bool:
	return state in [State.LOADING, State.IN_GAME]


@rpc("authority", "call_remote", "reliable")
func _rpc_lobby_state(ready_ids: Array, in_game: bool, level_id: String) -> void:
	_ready_ids.clear()
	for id: Variant in ready_ids:
		_ready_ids[int(id)] = true
	Game.level_name = level_id
	if in_game and state in [State.LOBBY, State.MENU]:
		show_loading(level_id) # joined a heist that is already running
	else:
		_refresh_lobby()


@rpc("authority", "call_remote", "reliable")
func _rpc_begin(level_id: String) -> void:
	_reset_game_state()
	show_loading(level_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_loaded() -> void:
	if multiplayer.is_server():
		_acks[multiplayer.get_remote_sender_id()] = true
		_ack_received.emit()


func _wait_for_acks() -> void:
	var deadline: int = Time.get_ticks_msec() + int(ACK_TIMEOUT * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var missing: bool = false
		for id: int in Net.players:
			if id != 1 and not _acks.has(id):
				missing = true
		if not missing:
			return
		await get_tree().create_timer(0.1).timeout
