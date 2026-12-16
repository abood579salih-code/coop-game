class_name ObjectiveBot
extends InputSource
## Test bot that plays using ONLY what a new player sees: the primary objective's waypoint (Objectives.primary_target)
## and the hint chip (Objectives.hint_action). It walks the navmesh toward the waypoint (straight at it when the mesh
## has no way), holds Shift when the chip says sprint, jumps when the chip says jump and a wall is ahead, holds E near
## the target when the chip says interact, takes the shrink/high-five keys from the chip. Proves a level can be finished by
## following the gold marker. Start it with --follow-objectives (needs --test-log); see install().

const ARRIVE: float = 0.7
const REPATH_EVERY: float = 1.0
const INTERACT_RANGE: float = 1.6
const JUMP_NEAR: float = 3.5

var player: Player
var objectives: Objectives
var _move: Vector2 = Vector2.ZERO
var _yaw: float = 0.0
var _held: Dictionary = {}
var _just: Dictionary = {}
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _repath: float = 0.0
var _last_target: Node3D = null
var _clock: float = 0.0
var _last_jump: float = -9.0
var _last_press: Dictionary = {}
var _last_pos: Vector3 = Vector3.ZERO
var _still: float = 0.0
var _heading: Vector3 = Vector3.ZERO
var _commit_until: float = 0.0
var _commit_heading: Vector3 = Vector3.ZERO


## Call from a level's _build: swaps the local player's InputSource for this bot once the player exists.
static func install(level: Node) -> void:
	var inst: Node = Node.new()
	inst.set_script(load("res://objectives/objective_installer.gd"))
	inst.name = "ObjectiveBotInstaller"
	level.add_child(inst)


func get_move() -> Vector2:
	return _move


func is_pressed(action: StringName) -> bool:
	return _held.has(action) or _just.has(action)


func just_pressed(action: StringName) -> bool:
	return _just.has(action)


func has_look_yaw() -> bool:
	return true


func get_look_yaw() -> float:
	return _yaw


func poll(delta: float) -> void:
	_clock += delta
	_just.clear()
	_held.clear()
	_move = Vector2.ZERO
	if player == null or not is_instance_valid(player) or player.knocked_out:
		return
	if objectives == null:
		objectives = Objectives.of(player.get_tree())
		return
	var target: Node3D = objectives.primary_target
	var pos: Vector3 = player.global_position
	var action: StringName = objectives.hint_action if not objectives.hint_is_done else &""
	if target == null:
		return
	if target != _last_target:
		_last_target = target
		_path = PackedVector3Array()
	var tpos: Vector3 = target.global_position
	var flat: float = Vector2(tpos.x - pos.x, tpos.z - pos.z).length()
	# a shrunk hero from the vent step walks back to size once the line has moved on
	if player.body_scale < 0.9 and not objectives.primary_text.begins_with("Shrink") and _clock - float(_last_press.get("unshrink", -9.0)) > 2.0:
		_press(&"power_1", "unshrink", 2.0)
		_press(&"power_2", "unshrink2", 2.0)
		_last_press["unshrink"] = _clock
	# the goal line is an instruction too: "Sprint ..." means hold sprint, and keep holding it (the chip ticks and leaves early)
	if objectives.primary_text.begins_with("Sprint") and not Cli.has("bot-no-sprint"):
		_held[&"sprint"] = true
	# the hint chip is the instruction
	match action:
		&"sprint":
			if not Cli.has("bot-no-sprint"): # test: a hero who ignores the chip and jogs (the gate must still let them through)
				_held[&"sprint"] = true
		&"jump":
			if flat < JUMP_NEAR and _clock - _last_jump > 0.6:
				_last_jump = _clock
				_just[&"jump"] = true
		&"power_1", &"power_2":
			if player.body_scale > 0.9 and flat < 3.0:
				_press(action, "power", 1.5)
		&"high_five":
			if flat < 3.0:
				_press(&"high_five", "hf", 1.0)
		&"interact":
			if flat < INTERACT_RANGE + 0.8:
				_held[&"interact"] = true
				_press(&"interact", "tap", 0.5)
	# targets that are not hinted but need E (dispensers, the mug) still need the press when we are on top of them
	if flat < INTERACT_RANGE and action != &"interact" and action != &"high_five":
		_press(&"interact", "tap2", 0.6)
	if flat < ARRIVE + (0.6 if action != &"" else 0.0) and action in [&"interact", &"high_five"]:
		return
	# steer: navmesh path, else straight at the waypoint
	_repath -= delta
	if _path.is_empty() or _repath <= 0.0:
		_repath = REPATH_EVERY
		var map: RID = player.get_world_3d().navigation_map
		var from: Vector3 = NavigationServer3D.map_get_closest_point(map, pos)
		var to: Vector3 = NavigationServer3D.map_get_closest_point(map, tpos)
		_path = NavigationServer3D.map_get_path(map, from, to, true)
		_path_i = 1 if _path.size() > 1 else 0
		if not _path.is_empty() and Vector2(_path[_path.size() - 1].x - tpos.x, _path[_path.size() - 1].z - tpos.z).length() > 2.5:
			_path = PackedVector3Array() # the mesh does not reach the waypoint (vents, barriers): go straight at it
	var aim: Vector3 = tpos
	if player.body_scale < 0.6:
		_path = PackedVector3Array() # shrunk: the navmesh is for full size heroes, go straight at it (the vent)
	if not _path.is_empty():
		while _path_i < _path.size() - 1 and Vector2(_path[_path_i].x - pos.x, _path[_path_i].z - pos.z).length() < ARRIVE:
			_path_i += 1
		aim = _path[_path_i]
		if _path_i == _path.size() - 1 and Vector2(aim.x - pos.x, aim.z - pos.z).length() < ARRIVE:
			aim = tpos # the mesh ends short of the waypoint (a doorway the bake left out): walk straight at it
	var step: Vector3 = Vector3(pos.x - _last_pos.x, 0.0, pos.z - _last_pos.z)
	if step.length() > 0.02:
		_heading = step.normalized()
	if flat < 1.2 and action != &"interact" and action != &"high_five" and _heading != Vector3.ZERO and _clock >= _commit_until:
		_commit_until = _clock + 2.0 # standing on a waypoint that is somewhere to get through (door, barrier): commit and go on
		_commit_heading = _heading
	if _clock < _commit_until:
		aim = pos + _commit_heading * 3.0
	_yaw = atan2(-(aim.x - pos.x), -(aim.z - pos.z))
	_move = Vector2(0.0, -1.0)
	# wedged on something we cannot path around: hop (barrier, kerb), and re-plan
	if Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length() < 0.02 * delta * 60.0 * 0.5:
		_still += delta
	else:
		_still = 0.0
	_last_pos = pos
	if _still > 0.8 and _clock - _last_jump > 0.8:
		_last_jump = _clock
		_just[&"jump"] = true
		_repath = 0.0


func _press(action: StringName, key: String, every: float) -> void:
	if _clock - float(_last_press.get(key, -9.0)) >= every:
		_last_press[key] = _clock
		_just[action] = true
