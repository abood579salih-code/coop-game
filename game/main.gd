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
const HUD_SCENE: PackedScene = preload("res://ui/hud.tscn")

var _level: Node
var _hud: Node
var _menu: Menu


func _ready() -> void:
	add_child(ControlsLayer.new()) # prompts, pause menu, rebinding, ping and quick chat (game/input/README.md)
	Net.local_name = Cli.get_value("name", "Player")
	Game.level_name = Cli.get_value("level", "test_level")
	Net.disconnected_from_host.connect(_show_menu)
	Game.phase_changed.connect(_submit_run)
	Net.connection_failed.connect(_show_menu)
	NetGuard.level_required.connect(func(_l: String) -> void:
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


## Counts a finished heist for the HQ (Fame, trophies, scrapbook page). No run_summary dict exists yet, so the report
## is built from Game state; richer fields (rank, score, loot, players) can be merged in once a summary exists.
func _submit_run(p: Game.Phase) -> void:
	if (p != Game.Phase.WON and p != Game.Phase.LOST) or Game.level_name == "hq":
		return
	var report: Dictionary = RunReport.make(p == Game.Phase.WON, "", Game.level_name)
	report["stats"] = {"alarms": Game.alarm_level, "collapse_left_s": maxf(Game.collapse_time_left, 0.0)}
	Meta.submit_run(RunReport.sanitize(report))


func _start_host(port: int) -> void:
	_enter_level()
	if Net.host(port) != OK:
		_show_menu()


func _start_join(ip: String, port: int) -> void:
	_enter_level()
	if Net.join(ip, port) != OK:
		_show_menu()


## The level (with its player spawner) must exist before connecting so replicated spawns have a place to land.
func _enter_level() -> void:
	_clear()
	var path: String = LEVELS.get(Game.level_name, LEVELS["test_level"])
	if not ResourceLoader.exists(path):
		push_warning("Level %s missing, using test_level" % Game.level_name)
		path = LEVELS["test_level"]
	_level = (load(path) as PackedScene).instantiate()
	add_child(_level)
	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	Sfx.music(&"hq" if Game.level_name == "hq" else &"stealth")


func _show_menu() -> void:
	_clear()
	Net.shutdown()
	Sfx.music(&"menu")
	_menu = Menu.new()
	_menu.host_requested.connect(func(n: String, port: int) -> void:
		Net.local_name = n
		_menu.queue_free()
		_start_host(port))
	_menu.join_requested.connect(func(n: String, ip: String, port: int) -> void:
		Net.local_name = n
		_menu.queue_free()
		_start_join(ip, port))
	add_child(_menu)


## Pause menu: "Leave heist".
func leave_heist() -> void:
	_show_menu()


func _clear() -> void:
	for n: Node in [_level, _hud, _menu]:
		if n != null and is_instance_valid(n):
			remove_child(n) # out of the tree now, so a new level with the same root name keeps its exact node path
			n.queue_free()
	_level = null
	_hud = null
	_menu = null


func _quit() -> void:
	Log.event("quit")
	Net.shutdown()
	get_tree().quit(0)
