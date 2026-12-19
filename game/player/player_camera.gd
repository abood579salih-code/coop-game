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
const WALL_MARGIN: float = 0.3 ## SpringArm3D margin (arm sphere radius is 0.35 in player.tscn)
const CAM_NEAR: float = 0.1
const HEAD_CLEARANCE: float = 0.25 ## the camera stops this far in front of a wall hit by the head -> camera ray
const CEIL_RAY: float = 0.5 ## how far above the pivot we look for a ceiling
const CEIL_MARGIN: float = 0.3 ## pivot stays this far below a ceiling
const MIN_ARM: float = 0.3
const PULL_IN_RATE: float = 30.0 ## fast: never show the wall
const RELEASE_RATE: float = 4.0 ## slow: never pop back out
const LEAN_SHIFT: float = 0.7 ## metres the pivot slides sideways at full lean
const LEAN_ROLL: float = 0.05 ## radians
const AIM_SHOULDER: float = 0.75
const AIM_ARM: float = 2.2
const AIM_FOV_DROP: float = 12.0
const HEAD_FRAC: float = 0.875 ## head height as a fraction of HEIGHT (1.4 m)

@export var zoom: float = 1.0 ## Grow > 1, Shrink < 1
@export var shoulder: float = 0.55 ## camera h_offset: how far the player sits left of screen centre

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
var _limit: float = INF ## smoothed arm length cap from the head -> camera ray
var _ceil_drop: float = 0.0 ## smoothed metres the pivot is lowered under a ceiling
var _lean: float = 0.0 ## smoothed lean input (-1..1)
var _aim: float = 0.0 ## smoothed 0..1 aim blend
var _fade: float = 0.0 ## current model transparency from camera proximity (0 visible .. 1 hidden)
var _excluded_ids: Array[int] = []
var _excluded_rids: Array[RID] = []


func _ready() -> void:
	top_level = true
	_base_length = _arm.spring_length
	_arm.margin = WALL_MARGIN
	_cam.near = CAM_NEAR
	FeelSettings.ensure_loaded()
	_connect_shake_events()


func setup(target: PhysicsBody3D) -> void:
	_target = target
	_refresh_excluded(true)
	_cam.current = true
	global_position = target.global_position + Vector3.UP * HEIGHT
	_smoothed = global_position
	_have_smoothed = true


## Kick the camera down (landing). `amount` in metres at scale 1.
func add_dip(amount: float) -> void:
	_dip_v -= amount * 14.0


func update_view(target_pos: Vector3, yaw: float, pitch: float, delta: float, lean: float = 0.0, aiming: bool = false) -> void:
	_refresh_excluded()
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
	_lean = lerpf(_lean, clampf(lean, -1.0, 1.0), 1.0 - exp(-14.0 * delta))
	_aim = lerpf(_aim, 1.0 if aiming else 0.0, 1.0 - exp(-10.0 * delta))
	var bob: Vector2 = _head_bob(p, delta)
	var pivot: Vector3 = _smoothed + Vector3.UP * (_dip + bob.x) + Basis(Vector3.UP, yaw) * Vector3.RIGHT * (_lean * LEAN_SHIFT)
	# The lagging pivot must stay on the player's side of any wall between it and the head.
	if p != null and p.suit == null:
		var head: Vector3 = target_pos + Vector3.UP * (HEIGHT * zoom * 0.8)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, pivot, 1, _excluded_rids)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pivot = (hit["position"] as Vector3) + (head - pivot).normalized() * WALL_MARGIN
	pivot = _ceiling_adjust(pivot, delta)
	global_position = pivot
	var shake: Vector3 = CameraShake.sample(delta)
	rotation = Vector3(pitch + shake.x, yaw + shake.y, shake.z + bob.y - _lean * LEAN_ROLL)
	# Sprint: FOV widens and the arm pulls back a little (both follow the eased sprint intensity).
	var t2: MovementTuning = p.tuning if p != null else null
	var k: float = p.feel.sprint_intensity if p != null and p.feel != null else 0.0
	var base_fov: float = t2.cam_fov if t2 != null else BASE_FOV
	var kick: float = k * (t2.cam_sprint_fov if t2 != null else 8.0) * FeelSettings.fov_kick
	_fov = base_fov + kick - AIM_FOV_DROP * _aim # PlayerFeel.sprint_intensity is already eased over cam_fov_in / cam_fov_out
	_cam.fov = _fov
	_arm_extra = k * (t2.cam_sprint_arm if t2 != null else 0.4)
	var desired: float = lerpf(_base_length + _arm_extra, AIM_ARM, _aim) * zoom
	_arm.spring_length = minf(desired, _clear_arm(target_pos, desired, delta))
	_cam.h_offset = lerpf(shoulder, AIM_SHOULDER, _aim) * zoom
	_update_fade(p, target_pos, delta)


var _excluded_at_msec: int = -1000


## Keep the arm in sync with who is a teammate: other players never push the camera.
func _refresh_excluded(force: bool = false) -> void:
	var now: int = Time.get_ticks_msec()
	if not force and now - _excluded_at_msec < 250:
		return
	_excluded_at_msec = now
	var ids: Array[int] = []
	var rids: Array[RID] = []
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var b: CollisionObject3D = n as CollisionObject3D
		if b != null:
			ids.append(b.get_instance_id())
			rids.append(b.get_rid())
	if _target != null and not rids.has(_target.get_rid()):
		ids.append(_target.get_instance_id())
		rids.append(_target.get_rid())
	if ids == _excluded_ids:
		return
	_excluded_ids = ids
	_excluded_rids = rids
	_arm.clear_excluded_objects()
	for r: RID in rids:
		_arm.add_excluded_object(r)


## Lower the pivot so it stays CEIL_MARGIN under a ceiling within CEIL_RAY above it (smoothed, fast in / slow out).
func _ceiling_adjust(pivot: Vector3, delta: float) -> Vector3:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pivot, pivot + Vector3.UP * CEIL_RAY, 1, _excluded_rids)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var want: float = 0.0
	if not hit.is_empty():
		want = CameraClip.ceiling_drop(pivot.y, (hit["position"] as Vector3).y, CEIL_MARGIN)
	_ceil_drop = CameraClip.smooth_asym(_ceil_drop, want, PULL_IN_RATE, RELEASE_RATE, delta, true)
	pivot.y -= _ceil_drop
	return pivot


## Cast head -> where the arm put the camera; if a wall is between, shorten the arm so the camera stays in front of it.
func _clear_arm(target_pos: Vector3, desired: float, delta: float) -> float:
	var head: Vector3 = target_pos + Vector3.UP * (HEIGHT * HEAD_FRAC)
	var hit_len: float = minf(_arm.get_hit_length(), desired)
	var cam_pos: Vector3 = global_position + global_basis.z * hit_len
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(head, cam_pos, 1, _excluded_rids)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var goal: float = desired
	if not hit.is_empty():
		var total: float = head.distance_to(cam_pos)
		var h: float = head.distance_to(hit["position"] as Vector3)
		goal = CameraClip.arm_length_after_pull(hit_len, total, h, HEAD_CLEARANCE, MIN_ARM)
	if _limit == INF:
		_limit = desired
	_limit = CameraClip.smooth_asym(_limit, goal, PULL_IN_RATE, RELEASE_RATE, delta, false)
	return _limit


func _update_fade(p: Player, target_pos: Vector3, delta: float) -> void:
	if p == null:
		return
	var head: Vector3 = target_pos + Vector3.UP * (HEIGHT * HEAD_FRAC)
	var goal: float = 1.0 - CameraClip.fade_alpha(_cam.global_position.distance_to(head))
	_fade = lerpf(_fade, goal, 1.0 - exp(-14.0 * delta))
	p.set_view_fade(snappedf(_fade, 0.02))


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
