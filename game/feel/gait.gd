class_name Gait
extends RefCounted
## Pure locomotion-clip selection and stride matching (no scene dependencies, so unit tests can run it).


## Playback rate that makes `clip` (authored at `authored` m/s) cover the ground at `speed`.
static func stride_rate(speed: float, authored: float, lo: float, hi: float) -> float:
	return clampf(speed / maxf(authored, 0.1), lo, hi)


## Which locomotion clip and rate to use at this ground speed. Pure, so tests can check the mapping.
## `have` = names of the available clips; `authored` = clip -> authored ground speed (m/s, measured per hero by
## tools/anim/retarget_ual.gd), falling back to the MovementTuning values. Returns {clip, rate}.
## Bands: idle below `idle_speed`; walk up to where walk and jog would run at the same rate ratio (geometric mean of
## their authored speeds); jog; sprint above the jog/sprint geometric mean; 0.3 m/s hysteresis on each split.
## Crouched: crouch_idle, crouch_walk while its stride can keep up (rate <= crouch_rate_max), otherwise the old
## `run` clip with the procedural crouch (PlayerFeel hips drop + CrewPose stride shortening), as before.
static func pick_ground(speed: float, crouching: bool, have: Array, m: MovementTuning, current: StringName = &"", authored: Dictionary = {}) -> Dictionary:
	var sp: Dictionary = {
		&"walk": float(authored.get(&"walk", m.walk_clip_speed)),
		&"jog": float(authored.get(&"jog", m.jog_clip_speed)),
		&"sprint": float(authored.get(&"sprint", m.sprint_clip_speed)),
		&"crouch_walk": float(authored.get(&"crouch_walk", m.crouch_walk_clip_speed)),
	}
	var h: float = 0.3
	if speed < m.idle_speed:
		return {"clip": &"crouch_idle" if crouching and &"crouch_idle" in have else &"idle", "rate": 1.0}
	if crouching:
		var cw_top: float = sp[&"crouch_walk"] * m.crouch_rate_max + (h if current == &"crouch_walk" else 0.0)
		if &"crouch_walk" in have and speed <= cw_top:
			return {"clip": &"crouch_walk", "rate": stride_rate(speed, sp[&"crouch_walk"], m.rate_min, m.crouch_rate_max)}
		return {"clip": &"run", "rate": stride_rate(speed, m.run_clip_speed, m.run_rate_min, m.run_rate_max)}
	if &"jog" in have and (&"walk" in have or &"sprint" in have):
		var wj: float = sqrt(sp[&"walk"] * sp[&"jog"])
		var js: float = sqrt(sp[&"jog"] * sp[&"sprint"])
		var clip: StringName = &"jog"
		if &"walk" in have and speed < wj + (h if current == &"walk" else -h):
			clip = &"walk"
		elif &"sprint" in have and speed > js + (-h if current == &"sprint" else h):
			clip = &"sprint"
		var hi: float = m.walk_rate_max if clip == &"walk" else m.rate_max
		return {"clip": clip, "rate": stride_rate(speed, sp[clip], m.rate_min, hi)}
	return {"clip": &"run", "rate": stride_rate(speed, m.run_clip_speed, m.run_rate_min, m.run_rate_max)}


## Clips that come from real motion capture-style libraries (tools/anim/retarget_ual.gd): CrewPose leaves their
## limbs alone (no stride shortening, arm tuck, elbow pump, run bob or pelvis sway; those fix the old `run` clip).
const REAL_CLIPS: Array[StringName] = [&"walk", &"jog", &"sprint", &"crouch_idle", &"crouch_walk", &"jump_start", &"fall", &"land_hard", &"slide"]


## Stride amplitude for the one `run` clip below its slowest playback rate: the clip cannot play slower than
## `rate_min`, so the limb swing is scaled toward the rest pose instead (shorter strides), and ground speed per
## cycle matches the body speed. 1.0 at or above authored * rate_min, 0 when standing.
static func stride_amp(speed: float, authored: float, rate_min: float) -> float:
	return clampf(speed / maxf(authored * rate_min, 0.1), 0.0, 1.0)


## Normalised time (0..1) in the `jump` clip to show for vertical speed `vy` (launch speed `v0`): the pose follows
## the arc instead of the clock, so a long fall never runs past the clip's end into the standing pose.
## Push-off 0.10 -> deepest tuck 0.5 at the apex -> legs reaching down to 0.72 when falling at 10 m/s or faster.
static func air_clip_pos(vy: float, v0: float) -> float:
	if vy >= 0.0:
		return lerpf(0.5, 0.1, clampf(vy / maxf(v0, 0.1), 0.0, 1.0))
	return lerpf(0.5, 0.72, clampf(-vy / 10.0, 0.0, 1.0))


## Running bob of the hips (metres, model scale), from the run phase 0..1 (0 and 0.5 = legs passing, 0.25 and
## 0.75 = feet furthest apart). A runner's centre of mass is lowest at mid-stance (legs passing) and highest in
## flight; the `run` clip has it the wrong way round (a walk's bob), so this replaces it: returns the full
## correction to add to the clip's hip height (`clip_dip` = the clip's own dip at stride extremes).
static func run_bob(phase: float, amount: float, clip_dip: float) -> float:
	var s: float = sin(TAU * phase)
	return clip_dip * s * s - amount * (1.0 - s * s)


## Pelvis yaw and roll (radians) for the run phase: the hip of the leg swinging forward goes forward, and the
## pelvis drops a little toward the swing leg. x = yaw (+ turns the right hip forward), y = roll.
static func pelvis_sway(phase: float, yaw_amp: float, roll_amp: float) -> Vector2:
	var s: float = sin(TAU * phase)
	return Vector2(yaw_amp * s, -roll_amp * s)


## One step of a damped spring toward `target`. state = (x, v); `freq` in Hz-like rad/s, `zeta` 1 = no overshoot.
static func spring_step(state: Vector2, target: float, freq: float, zeta: float, dt: float) -> Vector2:
	var x: float = state.x
	var v: float = state.y
	# Semi-implicit Euler, sub-stepped so long frames stay stable.
	var n: int = clampi(int(ceil(dt / 0.008)), 1, 8)
	var h: float = dt / n
	for i: int in n:
		v += (-freq * freq * (x - target) - 2.0 * zeta * freq * v) * h
		x += v * h
	return Vector2(x, v)


## Knee position for a two-bone leg (or arm) from root `a` reaching `target`, keeping the bend in the plane of the
## current knee `b` (falls back to `pole` when the limb is straight). Lengths l1 (a-b) and l2 (b-foot) are kept.
static func ik_knee(a: Vector3, b: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d: Vector3 = target - a
	var dir: Vector3 = d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var dist: float = clampf(d.length(), absf(l1 - l2) + 0.0001, l1 + l2 - 0.0001)
	var cos_a: float = clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var side: Vector3 = (b - a) - dir * dir.dot(b - a)
	if side.length() < 0.005:
		side = pole - dir * dir.dot(pole)
	side = side.normalized() if side.length() > 0.0001 else Vector3.FORWARD
	return a + dir * (l1 * cos_a) + side * (l1 * sqrt(maxf(0.0, 1.0 - cos_a * cos_a)))


## Swing of `anim` away from `rest` scaled by `k` and capped at `max_angle` radians (shoulders: the crew rigs
## have no clavicle weights, so big upper-arm swings drag the shoulder cap off the torso).
static func limit_swing(rest: Quaternion, anim: Quaternion, k: float, max_angle: float) -> Quaternion:
	var q: Quaternion = rest.slerp(anim, clampf(k, 0.0, 1.0))
	var ang: float = rest.angle_to(q)
	if ang > max_angle and ang > 0.0001:
		q = rest.slerp(q, max_angle / ang)
	return q


## Spring kick for a landing at `fall_speed` m/s: soft at 2 m/s, hard at 24 m/s and above.
static func landing_impulse(fall_speed: float, m: MovementTuning) -> float:
	return lerpf(m.land_impulse_soft, m.land_impulse_hard, clampf((fall_speed - 2.0) / 22.0, 0.0, 1.0))


## Horizontal speed multiplier right after a landing (heavy landings cost a little momentum).
static func landing_speed_keep(fall_speed: float, m: MovementTuning) -> float:
	return lerpf(1.0, m.hard_land_slow, clampf((fall_speed - m.hard_land_speed) / maxf(24.0 - m.hard_land_speed, 0.1), 0.0, 1.0))
