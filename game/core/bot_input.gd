class_name BotInput
extends InputSource
## Plays a timed script. Step format (JSON file is {"steps": [...]} or a bare array):
##   {"t": seconds, "move": [x, y], "press": ["interact"], "hold": ["sprint"],
##    "look_yaw": degrees, "look_pitch": degrees (absolute, negative = down; used by the Big Guy suit), "face_peer": peer_id}
## A step becomes active when time >= t and stays active until the next step. Missing "move" and "hold"
## keep their previous value; "press" fires once (just_pressed true for exactly one tick);
## "look_yaw" is absolute (0 = facing -Z, positive = counter-clockwise seen from above); "face_peer"
## turns toward that peer's player (-1 = nearest other player) every tick while active.
## move y = -1 is forward. Time only advances through poll(delta).

var steps: Array[Dictionary] = []
var time: float = 0.0
var finished: bool = false

var _index: int = 0
var _move: Vector2 = Vector2.ZERO
var _held: Dictionary = {}
var _just: Dictionary = {}
var _yaw: float = 0.0
var _has_yaw: bool = false
var _face_peer: int = 0
var _pitch: float = 0.0
var _has_pitch: bool = false


static func from_file(path: String) -> BotInput:
	var bot: BotInput = BotInput.new()
	if not FileAccess.file_exists(path):
		push_error("BotInput: missing file %s" % path)
		return bot
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var arr: Array = []
	if parsed is Array:
		arr = parsed
	elif parsed is Dictionary and (parsed as Dictionary).has("steps"):
		arr = (parsed as Dictionary)["steps"]
	else:
		push_error("BotInput: bad format in %s" % path)
	bot.set_steps(arr)
	return bot


func set_steps(arr: Array) -> void:
	steps.clear()
	for s: Variant in arr:
		if s is Dictionary:
			steps.append(s)
	steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("t", 0.0)) < float(b.get("t", 0.0)))
	time = 0.0
	_index = 0
	finished = steps.is_empty()


func poll(delta: float) -> void:
	_just.clear()
	time += delta
	while _index < steps.size() and float(steps[_index].get("t", 0.0)) <= time:
		_apply(steps[_index])
		_index += 1
	if _index >= steps.size():
		finished = true


func _apply(step: Dictionary) -> void:
	if step.has("move"):
		var m: Array = step["move"]
		_move = Vector2(float(m[0]), float(m[1])).limit_length(1.0)
	if step.has("hold"):
		_held.clear()
		for a: String in step["hold"]:
			_held[StringName(a)] = true
	if step.has("press"):
		for a: String in step["press"]:
			_just[StringName(a)] = true
	if step.has("look_yaw"):
		_yaw = deg_to_rad(float(step["look_yaw"]))
		_has_yaw = true
		_face_peer = 0
	if step.has("look_pitch"):
		_pitch = deg_to_rad(float(step["look_pitch"]))
		_has_pitch = true
	if step.has("face_peer"):
		_face_peer = int(step["face_peer"])


func get_move() -> Vector2:
	return _move


func is_pressed(action: StringName) -> bool:
	return _held.has(action) or _just.has(action)


func just_pressed(action: StringName) -> bool:
	return _just.has(action)


func has_look_yaw() -> bool:
	return _has_yaw


func get_look_yaw() -> float:
	return _yaw


func get_face_peer() -> int:
	return _face_peer


func has_look_pitch() -> bool:
	return _has_pitch


func get_look_pitch() -> float:
	return _pitch
