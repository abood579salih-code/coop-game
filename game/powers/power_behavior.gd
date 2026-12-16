class_name PowerBehavior
extends Node
## Base for power and fusion behaviors; one instance per (player, power id), child of that player's PowerController.
## Owner-side hooks (movement effects): can_activate / activate / physics_tick / deactivate.
## Host-side hooks (world effects, validated requests): host_activate / host_tick.
## `def` is a PowerDef or a FusionDef (both expose id, display_name, duration, cooldown-ish fields).

signal finished

var player: Player
var def: Resource
var active: bool = false
var time_left: float = 0.0 ## owner side
var host_time_left: float = 0.0 ## host side window (e.g. Stretch tangle check)
var toggleable: bool = false ## pressing the slot again ends it early
var role: StringName = &"" ## fusions: which recipe power this player contributed


func can_activate() -> bool:
	return not active


## Owner side. Subclasses call super() then apply movement effects.
func activate() -> void:
	active = true
	time_left = float(def.get("duration"))
	if time_left > 0.0 and player != null and def is PowerDef:
		time_left *= BoothLoadout.duration_mult(player.get_tree(), player.peer_id, (def as PowerDef).id)
	if time_left <= 0.0:
		_end()


func deactivate() -> void:
	if active:
		_end()


func _end() -> void:
	active = false
	finished.emit()


## Owner side, every physics tick while the controller is alive (after movement). Counts the duration down.
func physics_tick(delta: float) -> void:
	if active and float(def.get("duration")) > 0.0:
		time_left -= delta
		if time_left <= 0.0:
			deactivate()


## Host side: the owner asked to use this power. `aim` = {"origin": Vector3, "dir": Vector3, "pitch": float}.
func host_activate(_aim: Dictionary) -> void:
	pass


func host_tick(delta: float) -> void:
	host_time_left = maxf(host_time_left - delta, 0.0)


# --- shared helpers ---------------------------------------------------------

## Horizontal unit vector of the aim direction.
static func flat_dir(aim: Dictionary) -> Vector3:
	var d: Vector3 = aim["dir"]
	d.y = 0.0
	return d.normalized() if d.length() > 0.001 else Vector3.FORWARD


## Best target in front of the aim (horizontal cone), among other players and nodes in `object_group`.
static func pick_target(user: Player, aim: Dictionary, max_dist: float, object_group: StringName) -> Node3D:
	var origin: Vector3 = user.global_position
	var fwd: Vector3 = flat_dir(aim)
	var best: Node3D = null
	var best_score: float = 0.8 ## minimum cosine (about 37 degrees)
	var candidates: Array[Node] = user.get_tree().get_nodes_in_group(&"players")
	candidates.append_array(user.get_tree().get_nodes_in_group(object_group))
	for n: Node in candidates:
		var t: Node3D = n as Node3D
		if t == null or t == user:
			continue
		var to: Vector3 = t.global_position - origin
		var dist: float = to.length()
		if dist > max_dist or dist < 0.3:
			continue
		to.y = 0.0
		if to.length() < 0.01:
			continue
		var cos: float = fwd.dot(to.normalized())
		# Prefer well-aimed targets, break ties by distance.
		var score: float = cos - dist * 0.001
		if cos >= 0.8 and score > best_score:
			best_score = score
			best = t
	return best


## First collider along the aim ray (host physics), or {} if none.
static func ray(user: Player, origin: Vector3, to: Vector3) -> Dictionary:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, to)
	q.exclude = [user.get_rid()]
	return user.get_world_3d().direct_space_state.intersect_ray(q)
