extends Node
## Entry point. Command line (after `--`): --host, --join[=ip], --port=N, --name=X, --bot=path, --quit-after=sec,
## --test-log=file, --level=name. With no --host/--join the menu is shown.

const LEVELS: Dictionary = {
	"test_level": "res://world/test_level.tscn",
	"slice": "res://world/slice_level.tscn",
	"power_lab": "res://world/power_lab.tscn",
	"big_guy_lab": "res://world/big_guy_lab.tscn",
	"level_01": "res://levels/level_01/level_01.tscn",
}
const HUD_SCENE: PackedScene = preload("res://ui/hud.tscn")

var _level: Node
var _hud: Node
var _menu: Menu
var _waiting := false


func _ready() -> void:
	Net.local_name = Cli.get_value("name", "Player")
	Game.level_name = Cli.get_value("level", "test_level")
	Net.player_joined.connect(_notify_guest)
	Game.phase_changed.connect(_phase_changed)
	Net.disconnected_from_host.connect(_show_menu.bind("Host disconnected."))
	Net.connection_failed.connect(_show_menu.bind("Connection failed. Check the host IP and port."))
	if Cli.has("quit-after"):
		get_tree().create_timer(float(Cli.get_value("quit-after", "10"))).timeout.connect(_quit)
	var port: int = Cli.get_int("port", Net.DEFAULT_PORT)
	if Cli.has("host"):
		_start_host(port)
	elif Cli.has("join"):
		_start_join(Cli.get_value("join", "") if not Cli.get_value("join").is_empty() else "127.0.0.1", port)
	else:
		_show_menu()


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
	_hud.exit_requested.connect(_show_menu)
	Sfx.music(&"stealth")


func _phase_changed(phase: Game.Phase) -> void:
	if is_instance_valid(_level) and phase in [Game.Phase.WON, Game.Phase.LOST]:
		_level.process_mode = Node.PROCESS_MODE_DISABLED


func _open_lobby(alias: String, port: int, host: bool, ip := "") -> void:
	Net.local_name = alias
	# Preserve the menu while preparing the spawner for incoming peers.
	var front := _menu
	_menu = null
	_enter_level()
	_menu = front
	move_child(_menu, -1)
	_waiting = true
	_level.process_mode = Node.PROCESS_MODE_DISABLED
	_hud.visible = false
	_menu.lobby(port, host)
	var err := Net.host(port) if host else Net.join(ip, port)
	if err != OK:
		_show_menu("Could not open port or address.")
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.music(&"menu")


func _notify_guest(id: int, _info: Dictionary) -> void:
	if Net.is_host() and id != 1:
		_session.rpc_id(id, Game.level_name, _waiting)
	elif _waiting:
		_restore_cursor.call_deferred()


func _restore_cursor() -> void:
	if _waiting:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


@rpc("authority", "reliable")
func _session(mission: String, waiting: bool) -> void:
	if not _waiting:
		return
	if mission != Game.level_name:
		_show_menu.call_deferred("Pick the same mission as the host.")
	elif not waiting:
		_launch()


func _start_crew() -> void:
	if Net.is_host() and _waiting:
		_session.rpc(Game.level_name, false)
		_launch()


func _launch() -> void:
	_waiting = false
	_menu.queue_free()
	_menu = null
	_hud.visible = true
	if Game.phase not in [Game.Phase.WON, Game.Phase.LOST]:
		_level.process_mode = Node.PROCESS_MODE_INHERIT
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		Game._pick_music()


func _show_menu(message := "") -> void:
	_waiting = false
	Game.phase = Game.Phase.RIDE_IN
	Game.alarm_level = 0
	Game.planted_escape = ""
	Game.collapse_time_left = 0
	Sfx.loop(&"alarm_loop", false)
	_clear()
	Net.shutdown()
	Sfx.music(&"menu")
	_menu = Menu.new()
	_menu.host_requested.connect(func(n: String, port: int): _open_lobby(n, port, true))
	_menu.join_requested.connect(func(n: String, ip: String, port: int): _open_lobby(n, port, false, ip))
	_menu.launch_requested.connect(_start_crew)
	_menu.leave_requested.connect(_show_menu)
	add_child(_menu)
	if not message.is_empty():
		_menu.error_message(message)


func _clear() -> void:
	for n: Node in [_level, _hud, _menu]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_level = null
	_hud = null
	_menu = null


func _quit() -> void:
	Log.event("quit")
	Net.shutdown()
	get_tree().quit(0)
