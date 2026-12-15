class_name InputSource
extends Node
## Base class for anything that drives a Player. Gameplay code reads only this, never Input.*.
## The Player calls poll(delta) once at the start of every physics tick, then reads state.

## Movement in player-local terms: x = right, y = back (so forward is y = -1).
func get_move() -> Vector2:
	return Vector2.ZERO


## Look delta in radians accumulated since the last call (x = yaw, y = pitch). Consumes it.
func get_look_delta() -> Vector2:
	return Vector2.ZERO


func is_pressed(_action: StringName) -> bool:
	return false


func just_pressed(_action: StringName) -> bool:
	return false


## True when the source wants an absolute yaw (radians, 0 = facing -Z, counter-clockwise positive).
func has_look_yaw() -> bool:
	return false


func get_look_yaw() -> float:
	return 0.0


## BotInput only: an absolute pitch (radians, negative = looking down), used by the Big Guy's Hat.
func has_look_pitch() -> bool:
	return false


func get_look_pitch() -> float:
	return 0.0


## Peer id to face (BotInput only). 0 = none, -1 = nearest other player.
func get_face_peer() -> int:
	return 0


func poll(_delta: float) -> void:
	pass
