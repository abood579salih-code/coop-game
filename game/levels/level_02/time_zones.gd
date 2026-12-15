class_name Level02TimeZones
extends Node
## "Time follows the room." One zone per room (Area3D in group `time_zone`, metas `room_id` and `time_scale`, written by
## the generator). This node reads them once and answers "how fast does time run at this point?".
##
##   scale_at(pos)           0 = stopped, 0.5 = slow, 1 = normal, 2 = fast, 4 = blur
##   set_room_scale(id, s)   collapse shuffles call this; emits scale_changed and updates the Area3D meta `time_scale`
##
## Players are exempt: callers never ask for a player (scale_for_node() returns 1.0 for anything in group `players`).
## Anything else that lives in a room should multiply its delta (or divide its durations) by the scale at its position:
##   var tz := Level02TimeZones.of(self)
##   position += velocity * delta * tz.scale_at(global_position)   # moving thing
##   lifetime_left -= delta * tz.scale_at(global_position)         # timers, doodle lifetimes, hazards
## `delta_for(pos, delta)` and `duration_for(pos, seconds)` are the same thing spelled out. A prop carried through a
## doorway just starts getting a different answer on the next call, which is the "props change speed at doorways" rule.

signal scale_changed(room_id: String, scale: float)

const GROUP: StringName = &"time_zones" ## this node's group, so `Level02TimeZones.of(any_node)` finds it

var _zones: Array[Dictionary] = [] ## {id, box: AABB, base: float, scale: float, area: Area3D}
var _by_id: Dictionary = {} ## room id -> index into _zones


## Finds the instance under the same level as `node` (or null).
static func of(node: Node) -> Level02TimeZones:
	return node.get_tree().get_first_node_in_group(GROUP) as Level02TimeZones


## Reads every `time_zone` Area3D below `level`. Returns how many zones it found.
func setup(level: Node) -> int:
	add_to_group(GROUP)
	_zones.clear()
	_by_id.clear()
	for n: Node in level.get_tree().get_nodes_in_group(&"time_zone"):
		var area: Area3D = n as Area3D
		if area == null or not level.is_ancestor_of(area):
			continue
		var box: AABB = AABB()
		for c: Node in area.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var size: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
				box = AABB(area.global_position - size * 0.5, size)
		var s: float = float(area.get_meta("time_scale", 1.0))
		var id: String = String(area.get_meta("room_id", area.name))
		_by_id[id] = _zones.size()
		_zones.append({"id": id, "box": box, "base": s, "scale": s, "area": area})
	return _zones.size()


func room_count() -> int:
	return _zones.size()


## Room id whose zone holds `pos` ("" = outside every zone). Where zones overlap vertically (the Grand Hall is open up
## to the roof and the Mezzanine floor sits inside that column) the one whose floor is highest wins.
func room_at(pos: Vector3) -> String:
	var best: int = -1
	for i: int in _zones.size():
		var box: AABB = _zones[i]["box"]
		if box.has_point(pos) and (best == -1 or box.position.y > (_zones[best]["box"] as AABB).position.y):
			best = i
	return "" if best == -1 else String(_zones[best]["id"])


func scale_at(pos: Vector3) -> float:
	var id: String = room_at(pos)
	return 1.0 if id == "" else float(_zones[_by_id[id]]["scale"])


## Players keep their own time everywhere.
func scale_for_node(node: Node3D) -> float:
	return 1.0 if node.is_in_group(&"players") else scale_at(node.global_position)


func delta_for(pos: Vector3, delta: float) -> float:
	return delta * scale_at(pos)


## Real seconds a thing of `seconds` room-time lasts at `pos` (a 20 s Doodle is 40 s real in the 0.5x room). Infinite when stopped.
func duration_for(pos: Vector3, seconds: float) -> float:
	var s: float = scale_at(pos)
	return INF if s <= 0.0 else seconds / s


func get_room_scale(room_id: String) -> float:
	return float(_zones[_by_id[room_id]]["scale"]) if _by_id.has(room_id) else 1.0


func has_room(room_id: String) -> bool:
	return _by_id.has(room_id)


func set_room_scale(room_id: String, s: float) -> void:
	if not _by_id.has(room_id):
		return
	var z: Dictionary = _zones[_by_id[room_id]]
	if is_equal_approx(float(z["scale"]), s):
		return
	z["scale"] = s
	(z["area"] as Area3D).set_meta("time_scale", s)
	scale_changed.emit(room_id, s)


## Back to each room's design speed (new run).
func reset() -> void:
	for z: Dictionary in _zones:
		set_room_scale(String(z["id"]), float(z["base"]))
