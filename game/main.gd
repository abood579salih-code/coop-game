extends Node
## Entry point. Command line (after `--`): --host, --join[=ip], --port=N, --name=X, --bot=path, --quit-after=sec,
## --test-log=file, --level=name. With no --host/--join the menu is shown.

const LEVELS: Dictionary = {
	"test_level": "res://world/test_level.tscn",
	"slice": "res://world/slice_level.tscn",
	"power_lab": "res://world/power_lab.tscn",
	"big_guy_lab": "res://world/big_guy_lab.tscn",
	"level_01": "res://levels/level_01/level_01.tscn",
	"gadget_lab": "res://gadgets/gadget_lab.tscn",
	"move_lab": "res://world/move_lab.tscn",
	"level_00": "res://levels/level_00/level_00.tscn",
	"level_02": "res://levels/level_02/level_02.tscn",
	"level_03": "res://levels/level_03/level_03.tscn",
	"hq": "res://hq/hq.tscn",
}
const SUMMARY_WAIT: float = 0.4 ## seconds to wait for Game.run_summary before the HQ report is sent
const HUD_SCENE: PackedScene = preload("res://ui/hud.tscn")

## Campaign run number (1 to 5) per level id, for the campaign hooks.
const RUN_FOR_LEVEL: Dictionary = {"level_01": 1, "level_02": 2, "level_03": 3}

var last_receipt: Array[Dictionary] = [] ## RunBeats.receipt lines for the run just played
var _level: Node
var _hud: Node
var _lobby: Lobby ## legacy in-level lobby (ui/lobby.gd); the menu path now goes through the front end flow, kept for tests and --lobby
var _flow: FrontEndFlow ## title, host/join, lobby, loading card, results (game/frontend/, docs/FRONTEND_FLOW.md)
var _fade: Fade = Fade.new()
var _cines: CineHooks
var _flow_launched: bool = false ## the level was started from the front end flow (not --host / --join / bots)


func _ready() -> void:
	add_child(_fade)
	add_child(ControlsLayer.new()) # prompts, pause menu, rebinding, ping and quick chat (game/input/README.md)
	Net.local_name = Cli.get_value("name", "Player")
	Game.level_name = Cli.get_value("level", "test_level")
	Net.disconnected_from_host.connect(_show_menu)
	Game.phase_changed.connect(_submit_run)
	Net.connection_failed.connect(_show_menu)
	_flow = FrontEndFlow.new()
	add_child(_flow)
	_flow.host_requested.connect(_flow_host)
	_flow.join_requested.connect(_flow_join)
	_flow.start_level_requested.connect(func(_id: String) -> void:
		_flow_launched = true
		_enter_level()) # Game.level_name is already set
	_flow.level_exit_requested.connect(_clear)
	_flow.lobby_left.connect(_show_menu)
	_flow.quit_requested.connect(_quit)
	NetGuard.level_required.connect(func(_l: String) -> void:
		if not _flow.is_front_active(): # in the lobby the host's START brings us into the level
			_enter_level()
		NetGuard.level_ready())
	NetGuard.rejoin_requested.connect(_start_join)
	if Cli.has("quit-after"):
		get_tree().create_timer(float(Cli.get_value("quit-after", "10"))).timeout.connect(_quit)
	var port: int = Cli.get_int("port", Net.DEFAULT_PORT)
	if Cli.has("host"):
		_start_host(port)
		if Cli.has("shot-tour"):
			var tour: ShotTour = ShotTour.new()
			tour.out_dir = Cli.get_value("shot-tour", "user://shots")
			add_child(tour)
	elif Cli.has("join"):
		_start_join(Cli.get_value("join", "") if not Cli.get_value("join").is_empty() else "127.0.0.1", port)
	else:
		_show_menu()


## Counts a finished heist for the HQ (Fame, trophies, scrapbook page). The numbers come from Game.run_summary (the host
## builds it when the run ends and every peer receives it), so nothing is counted twice. The summary lands a moment after
## the phase flips, so wait briefly for it; levels without run counters (labs) simply send the basics.
func _submit_run(p: Game.Phase) -> void:
	if (p != Game.Phase.WON and p != Game.Phase.LOST) or Game.level_name == "hq":
		return
	if Game.run_summary.is_empty():
		await get_tree().create_timer(SUMMARY_WAIT).timeout
	var s: Dictionary = Game.run_summary
	var report: Dictionary = RunReport.make(p == Game.Phase.WON, "", Game.level_name)
	report["stats"] = {
		"alarms": float(s.get("max_alarm", Game.max_alarm)), "collapse_left_s": float(s.get("collapse_left_s", maxf(Game.collapse_time_left, 0.0))),
		"duration_s": float(s.get("duration_s", 0.0)), "fusions": float(s.get("fusions", 0)),
		"spotted": float(s.get("spotted", 0)), "caught": float(s.get("caught", 0)), "rescued": float(s.get("rescued", 0)),
	}
	if s.get("awards") is Array: # Caper Awards, best first; the newspaper quotes the first
		var awards: Array = []
		for a: Variant in s["awards"]:
			if a is Dictionary:
				awards.append({"title": str(a.get("title", "")), "who": str(a.get("name", ""))})
		report["awards"] = awards
	if s.get("players") is Array:
		report["players"] = s["players"]
	if s.get("exit") is String and s["exit"] != "":
		report["escape"] = s["exit"]
	Meta.submit_run(RunReport.sanitize(report))
	_campaign_after_run(p == Game.Phase.WON)


## Campaign hooks (game/campaign/README.md hook 3): the receipt for the run just played, then the ending if one is due.
## The receipt lines are kept in `last_receipt` for whichever debrief screen shows them; an ending plays as cards.
## Only the campaign levels (RUN_FOR_LEVEL) count as runs.
func _campaign_after_run(won: bool) -> void:
	var run: int = int(RUN_FOR_LEVEL.get(Game.level_name, 0))
	if run <= 0:
		return
	var names: Array = []
	for pl: Variant in Game.run_summary.get("players", []):
		if pl is Dictionary:
			names.append(str(pl.get("name", "")))
	var rctx: Dictionary = CampaignState.context(Meta.profile(), run, names)
	last_receipt = RunBeats.receipt(rctx, won, RunBeats.make_seed(Meta.profile(), run))
	var ending: String = CampaignState.pending_ending(Meta.profile())
	if ending == "":
		return
	var ec: EndingCards = EndingCards.new()
	add_child(ec)
	ec.finished.connect(func() -> void:
		CampaignState.mark_ending_seen(Meta.profile(), ending)
		Meta.save_profile())
	ec.music_cue.connect(func(id: String) -> void:
		var ad: AudioDirector = AudioDirector.get_instance()
		if ad != null:
			ad.play_cue(id))
	ec.play(EndingSequence.cards(ending, Meta.profile(), names))


func _start_host(port: int, with_lobby: bool = false) -> void:
	_enter_level()
	if Net.host(port) != OK:
		_show_menu()
	elif with_lobby:
		Game.set_lobby_hold(true)
		_open_lobby(true)


func _start_join(ip: String, port: int, with_lobby: bool = false) -> void:
	_enter_level()
	if Net.join(ip, port) != OK:
		_show_menu()
	elif with_lobby:
		_open_lobby(false)


## Crew lobby on top of the loaded level (menu launches only; --host / --join / bots skip it).
func _open_lobby(hosting: bool) -> void:
	if _lobby != null and is_instance_valid(_lobby):
		_lobby.queue_free()
	_lobby = Lobby.new()
	_lobby.setup(hosting)
	_lobby.leave_requested.connect(func() -> void:
		await _fade.cover()
		Game._apply_lobby_hold(false)
		_show_menu())
	add_child(_lobby)


## The level (with its player spawner) must exist before connecting so replicated spawns have a place to land.
func _enter_level() -> void:
	_clear()
	var path: String = LEVELS.get(Game.level_name, LEVELS["test_level"])
	if not ResourceLoader.exists(path):
		push_warning("Level %s missing, using test_level" % Game.level_name)
		path = LEVELS["test_level"]
	_level = (load(path) as PackedScene).instantiate()
	add_child(_level)
	CaperObjectives.attach_default(_level) # objective line + waypoint for heist levels that have none (game/objectives/)
	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	Sfx.music(&"hq" if Game.level_name == "hq" else &"stealth")
	_flow.on_level_ready()
	if _cines != null and is_instance_valid(_cines):
		_cines.queue_free()
		_cines = null
	if _flow_launched and CineHooks.enabled(): # signature cinematics only for real menu launches (game/cinematics/moments_cine/)
		_cines = CineHooks.new()
		add_child(_cines)
		_flow.results_delay = CineHooks.RESULTS_DELAY
		_cines.play_van()


func _show_menu() -> void:
	_clear()
	Net.shutdown()
	Sfx.music(&"menu")
	_flow.show_front() # title the first time, host/join afterwards; --fe=lobby|loading|results_win... for testing


## Front end asked to host / join: the lobby is already showing, the level loads when the host presses START (the level
## is not loaded during the lobby, so players cannot move and guards do not tick: Game.lobby_hold is not needed there).
func _flow_host(player_name: String, port: int) -> void:
	Net.local_name = player_name
	if Net.host(port) != OK:
		_flow.show_menu("Could not open port %d. Is another CAPERS already hosting?" % port)


func _flow_join(player_name: String, ip: String, port: int) -> void:
	Net.local_name = player_name
	if Net.join(ip, port) != OK:
		_flow.show_menu(NetGuard.last_message)


## Pause menu: "Leave heist".
func leave_heist() -> void:
	_show_menu()


func _clear() -> void:
	Game._apply_lobby_hold(false)
	for n: Node in [_level, _hud, _lobby, _cines]:
		if n != null and is_instance_valid(n):
			remove_child(n) # out of the tree now, so a new level with the same root name keeps its exact node path
			n.queue_free()
	_level = null
	_hud = null
	_lobby = null
	_cines = null


func _quit() -> void:
	Log.event("quit")
	Net.shutdown()
	get_tree().quit(0)
