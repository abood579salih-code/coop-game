class_name HqDoor
extends Node3D
## Sliding steel door (the vault). Opens when a player is within `trigger` metres; collision follows the panel.

var panel: Node3D
var body: StaticBody3D
var slide: Vector3 = Vector3(0, 0, 1.4)
var trigger: float = 3.2
var open: bool = false
var _t: float = 0.0
var _base: Vector3 = Vector3.ZERO


func setup(p: Node3D, b: StaticBody3D) -> void:
	panel = p
	body = b
	_base = p.position


func set_open(v: bool) -> void:
	open = v


static func openness_target(near: bool) -> float:
	return 1.0 if near else 0.0


func _process(delta: float) -> void:
	if panel == null or not is_inside_tree():
		return
	var near: bool = false
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		if n is Node3D and (n as Node3D).global_position.distance_to(global_position) <= trigger:
			near = true
	near = near or open
	_t = move_toward(_t, openness_target(near), delta / 0.9)
	panel.position = _base + slide * _t
	if body != null:
		for c: Node in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = _t > 0.5
