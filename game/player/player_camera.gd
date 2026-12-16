class_name PlayerCamera
extends Node3D
## Third-person over-the-shoulder rig (SpringArm3D + Camera3D). Exists only for the locally owned player.
## Detached from the player's transform (top_level) and driven from the physics tick; with physics interpolation on,
## the engine smooths it for rendering. Feel layers: follow lag (looser vertically), a ray from the head to the pivot
## so the lagging pivot never ends up inside a wall, the spring arm for the camera itself, shoulder offset,
## sprint FOV kick, landing dip, crouch lowering, and CameraShake (trauma based, global intensity in FeelSettings).

const HEIGHT: float = 1.6
## Follow rates, FOV, sprint distance and head bob live in MovementTuning (group "Camera"), read from the target Player.
const BASE_FOV: float = 70.0 ## used before a target exists
const SNAP_DIST: float = 6.0 ## farther than this (teleport, boarding the suit) the pivot snaps instead of gliding
const WALL_MARGIN: float = 0.15

@export var zoom: float = 1.0 ## Grow > 1, Shrink < 1
@export var shoulder: float = 0.7 ## camera h_offset: how far the player sits left of screen centre

@onready var _arm: SpringArm3D = $Arm
@onready var _cam: Camera3D = $Arm/Camera
var _base_length: float = 0.0
var _target: PhysicsBody3D
var _fov: float = BASE_FOV
var _dip: float = 0.0 ## current vertical offset (negative = camera lower)
var _dip_v: float = 0.0
var _crouch_drop: float = 0.0
var _smoothed: Vector3 = Vector3.ZERO
var _have_smoothed: bool = false
var _arm_extra: float = 0.0 ## metres added to the spring arm while sprinting
var _bob_phase: float = 0.0
var _bob_amp: float = 0.0
var _bob_roll: float = 0.0


func _ready() -> void:
	top_level = true
	_base_length = _arm.spring_length
	_arm.margin = WALL_MARGIN
	_cam.near = 0.08
	FeelSettings.ensure_loaded()
	_connect_shake_events()


func setup(target: PhysicsBody3D) -> void:
	_target = target
	_arm.add_excluded_object(target.get_rid())
	_cam.current = true
	global_position = target.global_position + Vector3.UP * HEIGHT
	_smoothed = global_position
	_have_smoothed = true


## Kick the camera down (landing). `amount` in metres at scale 1.
func add_dip(amount: float) -> void:
	_dip_v -= amount * 14.0


func update_view(target_pos: Vector3, yaw: float, pitch: float, delta: float) -> void:
	var p: Player = _target as Player
	var crouch: float = p.crouch_amount if p != null else 0.0
	_crouch_drop = lerpf(_crouch_drop, crouch * 0.45, 1.0 - exp(-12.0 * delta))
	# Landing dip: a damped spring around zero.
	_dip_v += (-140.0 * _dip - 16.0 * _dip_v) * delta
	_dip += _dip_v * delta
	var want: Vector3 = target_pos + Vector3.UP * (HEIGHT * zoom - _crouch_drop * zoom)
	if not _have_smoothed or _smoothed.distance_to(want) > SNAP_DIST:
		_smoothed = want
		_have_smoothed = true
	else:
		var t: MovementTuning = p.tuning if p != null else null
		var rh: float = t.cam_follow_h if t != null else 12.0
		var rv: float = t.cam_follow_v if t != null else 8.0
		_smoothed.x = lerpf(_smoothed.x, want.x, 1.0 - exp(-rh * delta))
		_smoothed.z = lerpf(_smoothed.z, want.z, 1.0 - exp(-rh * delta))
		_smoothed.y = lerpf(_smoothed.y, want.y, 1.0 - exp(-rv * delta))
	var bob: Vector2 = _head_bob(p, delta)
	var pivot: Vector3 = _smoothed + Vector3.UP * (_dip + bob.x)
	# The lagging pivot must stay on the player's side of any wall between it and the head.
	if p != null and p.suit == null:
		var head: Vector3 = target_pos + Vector3.UP * (HEIGHT * zoom * 0.8)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, pivot, 1, [p.get_rid()])
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pivot = (hit["position"] as Vector3) + (head - pivot).normalized() * WALL_MARGIN
	global_position = pivot
	var shake: Vector3 = CameraShake.sample(delta)
	rotation = Vector3(pitch + shake.x, yaw + shake.y, shake.z + bob.y)
	# Sprint: FOV widens and the arm pulls back a little (both follow the eased sprint intensity).
	var t2: MovementTuning = p.tuning if p != null else null
	var k: float = p.feel.sprint_intensity if p != null and p.feel != null else 0.0
	var base_fov: float = t2.cam_fov if t2 != null else BASE_FOV
	var kick: float = k * (t2.cam_sprint_fov if t2 != null else 8.0) * FeelSettings.fov_kick
	_fov = base_fov + kick # PlayerFeel.sprint_intensity is already eased over cam_fov_in / cam_fov_out
	_cam.fov = _fov
	_arm_extra = k * (t2.cam_sprint_arm if t2 != null else 0.4)
	_arm.spring_length = (_base_length + _arm_extra) * zoom
	_cam.h_offset = shoulder * zoom


## Head bob: a vertical sway locked to the footfalls (two per stride cycle) and a faint roll at sprint. Returns
## (vertical offset in metres, roll in radians). Fades out in the air, while crouch-sliding and when standing still.
func _head_bob(p: Player, delta: float) -> Vector2:
	if p == null or p.feel == null:
		return Vector2.ZERO
	var t: MovementTuning = p.tuning
	var speed: float = Vector2(p.velocity.x, p.velocity.z).length()
	var live: bool = p.feel.grounded and not p.sliding and not p.mantling and speed > 1.0
	var k: float = p.feel.sprint_intensity
	var amp_goal: float = lerpf(t.cam_bob_walk, t.cam_bob_sprint, k) * clampf(speed / t.walk_speed, 0.0, 1.0) if live else 0.0
	_bob_amp = lerpf(_bob_amp, amp_goal, 1.0 - exp(-8.0 * delta))
	_bob_roll = lerpf(_bob_roll, t.cam_bob_roll * k if live else 0.0, 1.0 - exp(-8.0 * delta))
	if live:
		_bob_phase += speed * delta / PlayerFeel.STRIDE_RUN * PI # one half-wave per footfall

	return Vector2(-absf(sin(_bob_phase)) * _bob_amp * FeelSettings.shake_scale, sin(_bob_phase) * _bob_roll * FeelSettings.shake_scale)


# --- shake triggers from game events -------------------------------------------

func _connect_shake_events() -> void:
	Game.phase_changed.connect(_on_phase)
	var tree: SceneTree = get_tree()
	tree.node_added.connect(_on_node_added)
	_scan_for_collapse(tree.root)


func _scan_for_collapse(n: Node) -> void:
	_on_node_added(n)
	for c: Node in n.get_children():
		_scan_for_collapse(c)


func _on_node_added(n: Node) -> void:
	var c: Collapse = n as Collapse
	if c != null and not c.section_fell.is_connected(_on_section_fell):
		c.section_fell.connect(_on_section_fell)


func _on_section_fell(_section: String) -> void:
	CameraShake.add(0.65)


func _on_phase(new_phase: Game.Phase) -> void:
	if new_phase == Game.Phase.GETAWAY:
		CameraShake.add(0.5)


func _exit_tree() -> void:
	if Game.phase_changed.is_connected(_on_phase):
		Game.phase_changed.disconnect(_on_phase)
	var tree: SceneTree = get_tree()
	if tree != null and tree.node_added.is_connected(_on_node_added):
		tree.node_added.disconnect(_on_node_added)
