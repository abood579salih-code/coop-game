extends Node
## Multiplayer test harness for the jar (used by tools/run_tests.sh scenario jar_rescue; also handy by hand).
## Same command line as main.gd: --host / --join=ip, --port, --name, --bot, --quit-after, --test-log.
## Extra: --jar-ko-after=S  host knocks out the first non-host player S seconds after it appears.
## The level is test_level plus one JarStation at (-3, 0, 4.2), 1.8 m in front of the host's spawn point.

var level: Node3D
var jars: JarSystem
var _ko_wait: float = -1.0


func _ready() -> void:
	Net.local_name = Cli.get_value("name", "Player")
	Game.level_name = Cli.get_value("level", "test_level")
	if Cli.has("quit-after"):
		get_tree().create_timer(float(Cli.get_value("quit-after", "10"))).timeout.connect(_quit)
	level = (load("res://world/test_level.tscn") as PackedScene).instantiate() as Node3D
	add_child(level)
	var station: JarStation = JarStation.new()
	station.name = "TestJar"
	station.position = Vector3(-3, 0, 4.2)
	level.add_child(station)
	jars = JarSystem.new()
	jars.attach(level)
	var port: int = Cli.get_int("port", Net.DEFAULT_PORT)
	if Cli.has("host"):
		Net.host(port)
	elif Cli.has("join"):
		Net.join(Cli.get_value("join", "127.0.0.1"), port)
	if Cli.has("jar-ko-after"):
		_ko_wait = float(Cli.get_value("jar-ko-after", "2"))


func _physics_process(delta: float) -> void:
	if _ko_wait < 0.0 or not multiplayer.is_server():
		return
	var victim: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id != 1:
			victim = p
	if victim == null:
		return
	_ko_wait -= delta
	if _ko_wait <= 0.0:
		_ko_wait = -1.0
		victim.knock_out(60.0)


func _quit() -> void:
	Log.event("quit")
	Net.shutdown()
	get_tree().quit(0)
