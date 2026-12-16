class_name TestWarps
extends Node
## Test helper shared by the slice and level 01: `--warps=t:x,y,z;t:x,y,z` teleports the LOCAL player at bot-clock
## time t (seconds since the local player exists). Only active with --test-log; the node does nothing otherwise.

var _warps: Array[Dictionary] = []
var _clock: float = 0.0


## Adds a TestWarps child to `parent` when --warps is given under --test-log.
static func install(parent: Node) -> void:
	if not (Log.enabled and Cli.has("warps")):
		return
	var w: TestWarps = TestWarps.new()
	w.name = "TestWarps"
	w.parse(Cli.get_value("warps"))
	parent.add_child(w)


func parse(spec: String) -> void:
	for part: String in spec.split(";", false):
		var bits: PackedStringArray = part.split(":", false)
		if bits.size() != 2:
			continue
		var c: PackedStringArray = bits[1].split(",", false)
		if c.size() != 3:
			continue
		_warps.append({"t": float(bits[0]), "pos": Vector3(float(c[0]), float(c[1]), float(c[2]))})
	_warps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))


func _physics_process(delta: float) -> void:
	if _warps.is_empty():
		return
	var me: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.is_multiplayer_authority():
			me = p
	if me == null:
		return
	_clock += delta
	while not _warps.is_empty() and float(_warps[0]["t"]) <= _clock:
		var w: Dictionary = _warps.pop_front()
		me.global_position = w["pos"]
		me.velocity = Vector3.ZERO
		me.announce_teleport()
		Log.event("test_warp", {"id": me.peer_id, "x": w["pos"].x, "y": w["pos"].y, "z": w["pos"].z})
