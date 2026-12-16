class_name RisingAcid
extends Node
## The getaway's rising acid (JSON acid): the sheet climbs from the gut to the deck along acid.level_y over the 75 s
## collapse, on every peer, driven by Game.collapse_time_left (synced 5x a second). Host: depth rules for heroes:
## under 0.5 m slows (logged; the movement stream owns speed), 0.5 to 1.5 m dissolves you in 3 s, deeper captures at
## once. Grown wades at half the depth, Shrunk dissolves at double. Also the idle stomach pool, lethal at any time.

signal hero_captured(peer_id: int, why: String)

const DESIGN_SECONDS: float = 75.0

var points: Array[Vector2] = [] ## (t, y)
var sheet: Node3D
var pool: AABB
var collapse_total: float = DESIGN_SECONDS
var y: float = -16.0

var _wading: Dictionary = {} ## peer -> seconds in wading depth


func setup(data: Dictionary) -> void:
	var acid: Dictionary = data.get("acid", {})
	y = float(acid.get("idle_y", -16.0))
	for p: Array in acid.get("level_y", []):
		points.append(Vector2(float(p[0]), float(p[1])))


## Acid height at design time `t` (seconds since the Pearl was lifted).
func level_at(t: float) -> float:
	if points.is_empty():
		return y
	if t <= points[0].x:
		return points[0].y
	for i: int in range(1, points.size()):
		if t <= points[i].x:
			var a: Vector2 = points[i - 1]
			var b: Vector2 = points[i]
			return lerpf(a.y, b.y, (t - a.x) / maxf(b.x - a.x, 0.001))
	return points[points.size() - 1].y


func _physics_process(delta: float) -> void:
	if Game.phase == Game.Phase.GETAWAY:
		var t: float = (collapse_total - Game.collapse_time_left) * DESIGN_SECONDS / maxf(collapse_total, 1.0)
		y = level_at(t)
		if sheet != null:
			sheet.position.y = y
	if not (not Net.is_online or multiplayer.is_server()):
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p.knocked_out:
			continue
		var feet: Vector3 = p.global_position
		if pool.has_point(feet):
			_capture(p, "acid_pool")
			continue
		if Game.phase != Game.Phase.GETAWAY:
			continue
		var depth: float = y - feet.y
		if p.body_scale > 1.5:
			depth *= 0.5
		elif p.body_scale < 0.6:
			depth *= 2.0
		if depth > 1.5:
			_capture(p, "acid_submerged")
		elif depth > 0.5:
			_wading[p.peer_id] = float(_wading.get(p.peer_id, 0.0)) + delta
			if float(_wading[p.peer_id]) >= 3.0:
				_capture(p, "acid_dissolved")
		else:
			_wading.erase(p.peer_id)


func _capture(p: Player, why: String) -> void:
	_wading.erase(p.peer_id)
	Log.event("acid_captured", {"id": p.peer_id, "why": why})
	hero_captured.emit(p.peer_id, why)
