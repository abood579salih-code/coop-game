class_name PlayerCamera
extends Node3D
## Third-person over-the-shoulder rig (SpringArm3D + Camera3D). Exists only for the locally owned player.
## Detached from the player's transform so physics jitter does not shake the view.

const HEIGHT: float = 1.6
const FOLLOW_RATE: float = 18.0

@export var zoom: float = 1.0 ## future: Grow > 1, Shrink < 1

@onready var _arm: SpringArm3D = $Arm
@onready var _cam: Camera3D = $Arm/Camera
var _base_length: float = 0.0


func _ready() -> void:
	top_level = true
	_base_length = _arm.spring_length


func setup(target: PhysicsBody3D) -> void:
	_arm.add_excluded_object(target.get_rid())
	_cam.current = true
	global_position = target.global_position + Vector3.UP * HEIGHT


func update_view(target_pos: Vector3, yaw: float, pitch: float, delta: float) -> void:
	var want: Vector3 = target_pos + Vector3.UP * (HEIGHT * zoom)
	global_position = global_position.lerp(want, 1.0 - exp(-FOLLOW_RATE * delta))
	rotation = Vector3(pitch, yaw, 0.0)
	_arm.spring_length = _base_length * zoom
