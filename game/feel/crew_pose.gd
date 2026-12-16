class_name CrewPose
extends SkeletonModifier3D
## Procedural layer over the crew clips, applied AFTER the AnimationPlayer on the visual skeleton only (never the
## collider). Every input is set each frame by CrewVisual from replicated state (velocity, flags) through PlayerFeel,
## so every peer computes the same pose. Replaces the old UpperBodyLead and the squash-and-stretch scaling:
## - stride amplitude: below the run clip's slowest rate the limb swing shrinks instead of the feet skating;
## - arms: upper-arm swing scaled and capped (the 19-bone crew rigs skin the shoulder cap to UpperArm up to ~9 cm
##   above the joint, so the clip's -55..+29 degree swing tore the shoulder off the torso), tucked in, elbows bent;
## - hips: runner's bob (lowest at mid-stance), pelvis yaw/roll sway, and a hip drop for landing, crouch and jump
##   push-off, with two-bone IK keeping the feet where the clip put them (knees bend, feet do not sink or float);
## - torso: lean from the hips into acceleration, shoulders counter-rotating against the pelvis, upper-body lead
##   into turns spread over spine, chest, neck and head (capped per bone);
## - head: keeps the gaze steadier against the body lean.

const ARM_BONES: Array[StringName] = [&"UpperArm", &"LowerArm", &"Hand"]
const LEG_BONES: Array[StringName] = [&"UpperLeg", &"LowerLeg", &"Foot"]
## Share of the upper-body lead per bone, applied in order (each is about the vertical, cumulative down the chain).
const LEAD_SHARES := {&"Spine": 0.3, &"Chest": 0.4, &"Neck": 0.1, &"Head": 0.2}
const LEAD_BONE_MAX: float = 0.3 ## radians of lead any one bone may add (about 17 degrees)

# --- inputs (set every frame by CrewVisual) ---
var lead_yaw: float = 0.0 ## radians the chest/head should face ahead of the hips
var run_weight: float = 0.0 ## 0..1 how much the run cycle layers apply (0 in the air, idle and specials)
var phase: float = 0.0 ## run clip phase 0..1
var speed: float = 0.0 ## ground speed at body scale 1 (m/s)
var stride_amp: float = 1.0 ## 0..1 limb swing kept (see Gait.stride_amp)
var arm_swing: float = 0.62 ## share of the clip's upper-arm swing kept
var arm_swing_max: float = deg_to_rad(34.0)
var elbow_bend: float = deg_to_rad(26.0) ## extra elbow flex while running (pumping arms)
var arm_tuck: float = deg_to_rad(7.0) ## arms in toward the body while running
var arm_raise: float = 0.0 ## radians the arms lift out to the sides (balance when falling)
var hips_drop: float = 0.0 ## metres (model scale) the hips go down with the feet kept planted
var torso_pitch: float = 0.0 ## radians forward lean from the hips (+ = forward)
var head_counter: Vector2 = Vector2.ZERO ## (pitch, roll) of the whole-body lean the head should partly cancel
var bob: float = 0.028 ## running bob, metres
var clip_dip: float = 0.042 ## the run clip's own hip dip at stride extremes (rig_meshy.py), removed by run_bob
var pelvis_yaw: float = deg_to_rad(6.0)
var pelvis_roll: float = deg_to_rad(2.5)
var shoulder_counter: float = deg_to_rad(5.0) ## shoulders turn against the pelvis
var special: bool = false ## high five / power up: leave the clip alone except lead and hips

var _ok: bool = false
var _hips: int = -1
var _spine: int = -1
var _chest: int = -1
var _neck: int = -1
var _head: int = -1
var _arm: Dictionary = {} ## side -> [upper, lower, hand]
var _leg: Dictionary = {} ## side -> [upper, lower, foot]
var _rest_local: Dictionary = {} ## bone -> rest local rotation
var _rest_global: Dictionary = {} ## bone -> rest global rotation


func _ready() -> void:
	_bind()


func _bind() -> void:
	var sk: Skeleton3D = get_parent() as Skeleton3D
	if sk == null:
		return
	_hips = sk.find_bone(&"Hips")
	_spine = sk.find_bone(&"Spine")
	_chest = sk.find_bone(&"Chest")
	_neck = sk.find_bone(&"Neck")
	_head = sk.find_bone(&"Head")
	for side: String in ["Right", "Left"]:
		var a: Array[int] = []
		var l: Array[int] = []
		for n: StringName in ARM_BONES:
			a.append(sk.find_bone(side + n))
		for n: StringName in LEG_BONES:
			l.append(sk.find_bone(side + n))
		_arm[side] = a
		_leg[side] = l
	for i: int in sk.get_bone_count():
		_rest_local[i] = sk.get_bone_rest(i).basis.get_rotation_quaternion()
		_rest_global[i] = sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
	_ok = _hips >= 0 and _spine >= 0 and _chest >= 0
	for side: String in _leg:
		for b: int in _leg[side]:
			_ok = _ok and b >= 0
		for b: int in _arm[side]:
			_ok = _ok and b >= 0


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or not _ok:
		return
	var rw: float = clampf(run_weight, 0.0, 1.0)
	# 1. Limb amplitude and the shoulder-safe arm swing (local space, relative to the rest pose).
	if not special:
		for side: String in _leg:
			for b: int in _leg[side]:
				_scale_local(sk, b, stride_amp, PI)
			var arm: Array = _arm[side]
			_scale_local(sk, arm[0], stride_amp * arm_swing, arm_swing_max)
			_scale_local(sk, arm[1], stride_amp, PI)
			# Tuck the upper arm in toward the body, then bend the elbow (axes carried by the parent's motion).
			var d: float = 1.0 if side == "Right" else -1.0
			var out: float = arm_raise - arm_tuck * rw
			if absf(out) > 0.0001:
				_rotate_global(sk, arm[0], _carried(sk, _chest, Vector3.BACK), d * out)
			if rw > 0.0:
				_rotate_global(sk, arm[1], _carried(sk, arm[0], Vector3.RIGHT), elbow_bend * rw * stride_amp)
	# 2. Remember where the clip put the feet.
	var feet: Dictionary = {}
	for side: String in _leg:
		var f: int = _leg[side][2]
		feet[side] = sk.get_bone_global_pose(f)
	# 3. Hips: drop + running bob, pelvis sway.
	var hp: Vector3 = sk.get_bone_pose_position(_hips)
	hp.y += -maxf(hips_drop, 0.0) + rw * Gait.run_bob(phase, bob * clampf(speed / 6.0, 0.4, 1.3), clip_dip)
	sk.set_bone_pose_position(_hips, hp)
	var sway: Vector2 = Gait.pelvis_sway(phase, pelvis_yaw, pelvis_roll) * rw * stride_amp
	if absf(sway.x) + absf(sway.y) > 0.0001:
		var hq: Quaternion = sk.get_bone_pose_rotation(_hips)
		sk.set_bone_pose_rotation(_hips, Quaternion(Vector3.UP, sway.x) * Quaternion(Vector3.BACK, sway.y) * hq)
	# 4. Legs: two-bone IK back onto the recorded feet (knees bend for a drop, feet stay locked to the clip).
	var fwd: Vector3 = Quaternion(Vector3.UP, sway.x) * Vector3.FORWARD
	for side: String in _leg:
		_leg_ik(sk, _leg[side], feet[side], fwd)
	# 5. Torso: lean from the hips, then the turn lead + shoulder counter-rotation.
	if absf(torso_pitch) > 0.0001:
		_rotate_global(sk, _spine, Vector3.RIGHT, -torso_pitch * 0.55)
		_rotate_global(sk, _chest, Vector3.RIGHT, -torso_pitch * 0.45)
	var counter: float = -shoulder_counter * sin(TAU * phase) * rw * stride_amp
	if rw > 0.0:
		# The clip twists spine and chest the same way as the pelvis (ipsilateral, robotic): cancel that twist
		# so the shoulders end up turned against the hips.
		var now: float = _yaw_of(sk, _chest)
		var fix: float = (counter - now) * rw
		_rotate_global(sk, _spine, Vector3.UP, fix * 0.5)
		_rotate_global(sk, _chest, Vector3.UP, fix * 0.5)
	var lead: float = clampf(lead_yaw, -1.0, 1.0)
	if absf(lead) > 0.002:
		for n: StringName in LEAD_SHARES:
			var b: int = {&"Spine": _spine, &"Chest": _chest, &"Neck": _neck, &"Head": _head}[n]
			if b >= 0:
				_rotate_global(sk, b, Vector3.UP, clampf(lead * LEAD_SHARES[n], -LEAD_BONE_MAX, LEAD_BONE_MAX))
	# 6. Head: keep the gaze steadier against the body lean and the torso pitch.
	if _head >= 0 and _neck >= 0:
		var hpitch: float = (head_counter.x + torso_pitch) * 0.6
		var hroll: float = -head_counter.y * 0.5
		if absf(hpitch) + absf(hroll) > 0.0005:
			_rotate_global(sk, _neck, _carried(sk, _chest, Vector3.RIGHT), hpitch * 0.4)
			_rotate_global(sk, _head, _carried(sk, _chest, Vector3.RIGHT), hpitch * 0.6)
			_rotate_global(sk, _head, _carried(sk, _chest, Vector3.BACK), hroll)


func _scale_local(sk: Skeleton3D, b: int, k: float, max_angle: float) -> void:
	if k >= 0.999 and max_angle >= PI:
		return
	sk.set_bone_pose_rotation(b, Gait.limit_swing(_rest_local[b], sk.get_bone_pose_rotation(b), k, max_angle))


## Rest-frame `axis` carried by bone `b`'s current rotation away from its rest (so "elbow flex" stays the elbow's).
func _carried(sk: Skeleton3D, b: int, axis: Vector3) -> Vector3:
	var g: Quaternion = sk.get_bone_global_pose(b).basis.get_rotation_quaternion()
	return ((g * (_rest_global[b] as Quaternion).inverse()) * axis).normalized()


## Rotate bone `b` by `angle` about a skeleton-space `axis` through its own joint.
func _rotate_global(sk: Skeleton3D, b: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 0.00001 or b < 0:
		return
	_set_global_rot(sk, b, Quaternion(axis.normalized(), angle) * sk.get_bone_global_pose(b).basis.get_rotation_quaternion())


func _set_global_rot(sk: Skeleton3D, b: int, g: Quaternion) -> void:
	var parent: int = sk.get_bone_parent(b)
	var pg: Quaternion = sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(b, (pg.inverse() * g).normalized())


## Yaw (about skeleton up) of bone `b` relative to its rest facing.
func _yaw_of(sk: Skeleton3D, b: int) -> float:
	var f: Vector3 = _carried(sk, b, Vector3.FORWARD)
	return atan2(-f.x, -f.z)


func _leg_ik(sk: Skeleton3D, bones: Array, foot: Transform3D, fwd: Vector3) -> void:
	var up: int = bones[0]
	var lo: int = bones[1]
	var ft: int = bones[2]
	var a: Vector3 = sk.get_bone_global_pose(up).origin
	var b: Vector3 = sk.get_bone_global_pose(lo).origin
	var c: Vector3 = sk.get_bone_global_pose(ft).origin
	if c.distance_squared_to(foot.origin) < 0.000001:
		return
	var l1: float = a.distance_to(b)
	var l2: float = b.distance_to(c)
	var knee: Vector3 = Gait.ik_knee(a, b, foot.origin, l1, l2, fwd)
	_set_global_rot(sk, up, Quaternion((b - a).normalized(), (knee - a).normalized()) * sk.get_bone_global_pose(up).basis.get_rotation_quaternion())
	b = sk.get_bone_global_pose(lo).origin
	c = sk.get_bone_global_pose(ft).origin
	if (c - b).length() > 0.0001 and (foot.origin - b).length() > 0.0001:
		_set_global_rot(sk, lo, Quaternion((c - b).normalized(), (foot.origin - b).normalized()) * sk.get_bone_global_pose(lo).basis.get_rotation_quaternion())
	_set_global_rot(sk, ft, foot.basis.get_rotation_quaternion())


## Test/render helper: drive the inputs as a full-speed run or a jump would.
func debug_pose(clip: String, t: float, args: Dictionary) -> void:
	phase = t
	speed = float(args.get("speed", "6"))
	run_weight = 1.0 if clip == "run" else 0.0
	stride_amp = Gait.stride_amp(speed, 5.5, 0.6) if clip == "run" else 1.0
	hips_drop = float(args.get("drop", "0"))
	torso_pitch = float(args.get("tp", "0.08")) if clip == "run" else 0.0
