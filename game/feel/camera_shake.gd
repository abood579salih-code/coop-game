class_name CameraShake
extends RefCounted
## Trauma-based camera shake. `CameraShake.add(0.4)` from anywhere (hard landing 0.3-0.5, Grow stomp 0.25,
## collapse 0.6). Trauma decays on its own; the camera reads `sample()` once per tick. Shake strength is trauma^2
## times FeelSettings.shake_scale, so small hits stay subtle and big ones stack.

const MAX_YAW: float = 0.045 ## radians at trauma 1
const MAX_PITCH: float = 0.035
const MAX_ROLL: float = 0.03
const DECAY: float = 1.1 ## trauma per second

static var trauma: float = 0.0
static var _t: float = 0.0
static var _noise: FastNoiseLite


static func add(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)


static func reset() -> void:
	trauma = 0.0


## Advance by `delta` and return the rotation offset (pitch, yaw, roll) to add to the camera.
static func sample(delta: float) -> Vector3:
	trauma = maxf(trauma - DECAY * delta, 0.0)
	if trauma <= 0.0:
		return Vector3.ZERO
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.frequency = 1.0
	_t += delta * 38.0
	var s: float = trauma * trauma * FeelSettings.shake_scale
	return Vector3(_noise.get_noise_2d(_t, 11.0) * MAX_PITCH, _noise.get_noise_2d(_t, 53.0) * MAX_YAW, _noise.get_noise_2d(_t, 97.0) * MAX_ROLL) * s


## Shake that fades with distance from the local player (full inside `full_dist`, nothing past `zero_dist`).
## Cosmetic helper for power effects seen by every peer. Falls back to the viewport camera, and does nothing without either.
static func add_near(tree: SceneTree, pos: Vector3, amount: float, full_dist: float = 6.0, zero_dist: float = 20.0) -> void:
	if tree == null:
		return
	var ref: Variant = null
	for n: Node in tree.get_nodes_in_group(&"players"):
		var pl: Node3D = n as Node3D
		if pl != null and pl.is_multiplayer_authority():
			ref = pl.global_position
			break
	if ref == null:
		var cam: Camera3D = tree.root.get_camera_3d()
		if cam == null:
			return
		ref = cam.global_position
	var d: float = (ref as Vector3).distance_to(pos)
	add(amount * clampf(inverse_lerp(zero_dist, full_dist, d), 0.0, 1.0))
