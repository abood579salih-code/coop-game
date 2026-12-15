class_name ElevatorFusion
extends FusionBehavior
## Grow + Phase. Everyone in the fusion (both players plus anyone within 3 m) sinks through `phase_floor` bodies
## to the level below at a gentle SINK_SPEED. Runs entirely on each rider's owner.

const SINK_SPEED: float = 2.2


func on_start() -> void:
	_set_exceptions(true)


func on_end() -> void:
	_set_exceptions(false)


func physics_tick(_delta: float) -> void:
	if player.velocity.y < -SINK_SPEED:
		player.velocity.y = -SINK_SPEED


func _set_exceptions(on: bool) -> void:
	for n: Node in player.get_tree().get_nodes_in_group(&"phase_floor"):
		var b: PhysicsBody3D = n as PhysicsBody3D
		if b == null:
			continue
		if on:
			player.add_collision_exception_with(b)
		else:
			player.remove_collision_exception_with(b)
