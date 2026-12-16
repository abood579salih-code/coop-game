extends Node
## Playtest entry scene. Runs the normal game (res://main.tscn, same command line as tools/run_tests.sh) and, once this
## peer's own Player exists, swaps its InputSource for a playtest bot (playtest_bot.gd). No game file is changed.
## Extra flags (after `--`): --role=route_host|route_cases|route_street|route_crown|explore, --seed=N.
## Run through tools/playtest/run_playtest.sh, which starts 4 processes and calls analyze.py.

const MAIN: PackedScene = preload("res://main.tscn")
const BOT: GDScript = preload("res://tests/playtest/playtest_bot.gd")

var _installed: bool = false


func _ready() -> void:
	add_child(MAIN.instantiate())


func _physics_process(_delta: float) -> void:
	if _installed:
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or not p.is_multiplayer_authority() or p.input_source == null:
			continue
		var level: Node = p.get_parent().get_parent() # Level01/Players/<id>
		var old: InputSource = p.input_source
		var bot: InputSource = BOT.new()
		bot.name = "PlaytestBot"
		p.add_child(bot)
		bot.setup(p, level, Cli.get_value("role", "explore"), Cli.get_int("seed", 1))
		p.input_source = bot
		Log.event("pt_harness", {"role": Cli.get_value("role", "explore"), "engine": Engine.get_version_info()["string"]})
		old.queue_free()
		_installed = true
		return
