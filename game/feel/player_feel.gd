class_name PlayerFeel
extends Node
## Cosmetic feel layer on every Player (all peers): lean into turns, forward lean with speed, landing / push-off /
## crouch compression (knees bend through CrewPose; the model is never scaled), footstep cadence with
## surface-based sounds, landing/slide/mantle dust, and camera shake triggers (hard landings, Grow stomps).
## Remote players have no input, so ground contact and landings are derived from the replicated velocity and a
## short ray under the visual. Footsteps are audio only: the Grow noise for guards stays in GrowBehavior.

signal footstep(foot: int, surface: StringName, strength: float)
## Sprint read-out for the HUD (speed lines, vignette): 0 = jogging or slower, 1 = full sprint. Emitted on the local
## player only, when the value moved by more than 0.02, and once more with 0.0 when the sprint ends.
signal sprint_intensity_changed(k: float)

const STRIDE_WALK: float = 1.1 ## metres between footfalls at scale 1 below jog speed
const STRIDE_RUN: float = 1.95 ## = half the `run` clip's cycle (0.708 s) at its authored 5.5 m/s: the footstep follows the animated foot
const HARD_LANDING: float = 12.0 ## fall speed (m/s) from which the camera shakes
const MAX_AUDIBLE: float = 30.0
const STOMP_SCALE: float = 1.5 ## body scale from which steps shake the local camera

var player: Player
var _comp: Vector2 = Vector2.ZERO ## leg compression spring (x = 0..1 amount, y = velocity): landings, stops, mantles
var _push: float = 0.0 ## seconds left of the jump push-off (legs extend out of a crouch while the body already rises)
var _step_off: float = 0.0 ## metres the visual still lags below the body after a step-up snap
var _was_rising: bool = false
var _lean_roll: float = 0.0
var _lean_pitch: float = 0.0
var _prev_yaw: float = 0.0
var _yaw_rate: float = 0.0
var _stride_acc: float = 0.0
var _foot: int = 0
var _was_grounded: bool = true
var _min_vy: float = 0.0
var _prev_pos: Vector3 = Vector3.ZERO
var _local: bool = false
var _surface: StringName = &"concrete"
var _dust_cd: float = 0.0
var grounded: bool = true ## ground contact this tick (owner: is_on_floor, remote: short ray)
var sprint_intensity: float = 0.0 ## smoothed 0..1, see sprint_intensity_changed
var accel_fwd: float = 0.0 ## smoothed acceleration along the facing (m/s^2), drives the start/stop pitch
var lead_yaw: float = 0.0 ## radians the chest and head are ahead of the hips (CrewPose reads this)
var hips_drop: float = 0.0 ## metres (model scale) CrewPose lowers the hips with the feet planted
var torso_pitch: float = 0.0 ## radians of forward lean from the hips (CrewPose)
## Parts of hips_drop / torso_pitch that come from the landing spring and the crouch, so CrewVisual can remove them
## while a real clip (land_hard, crouch_idle, crouch_walk) already does that motion.
var land_drop_part: float = 0.0
var land_torso_part: float = 0.0
var crouch_drop_part: float = 0.0
var crouch_torso_part: float = 0.0
var arm_raise: float = 0.0 ## radians the arms open out when falling (CrewPose)
var body_lean: Vector2 = Vector2.ZERO ## (forward pitch, roll) of the whole model, for the head counter in CrewPose
var _sent_intensity: float = 0.0
var _prev_speed: float = 0.0
var _prev_vel: Vector3 = Vector3.ZERO


func setup(p: Player) -> void:
	player = p
	_local = p.is_multiplayer_authority()
	_prev_yaw = p.rotation.y
	_prev_pos = p.global_position
	if _local:
		p.landed.connect(_on_landed)
		p.slide_started.connect(_on_slide)
		p.mantle_started.connect(_on_mantle)
	if DisplayServer.get_name() == "headless":
		set_process(false)


## Jump fired (owner from Player, remotes from the replicated velocity): the visual starts crouched and the legs
## extend over push_time while the body is already rising, so the take-off is never delayed.
func on_jump() -> void:
	_push = player.tuning.jump_push_time
	_comp = Vector2.ZERO
	_stride_acc = 0.0


## Step-up snap (Player._try_step_up raised the body by `rise` in one tick): ease the visual up instead.
func on_step_up(rise: float) -> void:
	_step_off = minf(_step_off + rise, 0.6)


func on_mantle_end() -> void:
	_comp.y += 8.0
	DustFx.puff(get_tree(), player.global_position, 0.5, player.body_scale)


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var yaw: float = player.rotation.y
	_yaw_rate = lerpf(_yaw_rate, angle_difference(_prev_yaw, yaw) / maxf(delta, 0.0001), 0.35)
	_prev_yaw = yaw
	_dust_cd = maxf(_dust_cd - delta, 0.0)
	grounded = _grounded()
	if not _local:
		_remote_landing(grounded)
	var h: Vector2 = Vector2(player.velocity.x, player.velocity.z)
	var speed: float = h.length()
	_track_motion(h, speed, delta)
	if player.mantling or player.knocked_out or player.suit != null:
		_stride_acc = 0.0
	elif grounded and speed > 1.0:
		var sc: float = player.body_scale
		var running: bool = speed > 6.4 * MovementTuning.speed_scale_for(sc)
		var stride: float = (STRIDE_RUN if speed > 3.2 * MovementTuning.speed_scale_for(sc) else STRIDE_WALK) * pow(sc, 0.8)
		if player.sliding:
			stride = 99.0
		_stride_acc += speed * delta
		if _stride_acc >= stride:
			_stride_acc = 0.0
			_foot = 1 - _foot
			_step(running)
	else:
		_stride_acc = minf(_stride_acc, 0.5)
	if player.sliding and _dust_cd <= 0.0 and speed > 3.0:
		_dust_cd = 0.12
		DustFx.puff(get_tree(), player.global_position, 0.25, player.body_scale, -Vector3(player.velocity.x, 0, player.velocity.z))
	_was_grounded = grounded


## Sprint intensity, forward acceleration (start/stop pitch) and the upper-body lead, for every peer from the velocity.
func _track_motion(h: Vector2, speed: float, delta: float) -> void:
	var m: MovementTuning = player.tuning
	var ss: float = MovementTuning.speed_scale_for(player.body_scale)
	var lo: float = m.walk_speed * ss
	var hi: float = m.sprint_speed * ss
	var want_k: float = clampf((speed - lo) / maxf(hi - lo, 0.1), 0.0, 1.0) if grounded and not player.sliding else 0.0
	var tc: float = m.cam_fov_in if want_k > sprint_intensity else m.cam_fov_out
	sprint_intensity = lerpf(sprint_intensity, want_k, 1.0 - exp(-3.0 * delta / tc))
	if sprint_intensity < 0.01:
		sprint_intensity = 0.0
	if _local and (absf(sprint_intensity - _sent_intensity) > 0.02 or (sprint_intensity == 0.0 and _sent_intensity != 0.0)):
		_sent_intensity = sprint_intensity
		sprint_intensity_changed.emit(sprint_intensity)
	# Forward acceleration along the facing, smoothed over about 0.1 s.
	var fwd: Vector3 = -player.global_basis.z
	var dv: Vector3 = (player.velocity - _prev_vel) / maxf(delta, 0.0001)
	_prev_vel = player.velocity
	accel_fwd = lerpf(accel_fwd, clampf(dv.x * fwd.x + dv.z * fwd.z, -60.0, 60.0), 1.0 - exp(-14.0 * delta))
	# Stop settle: a small dip when a jog or sprint ends on the ground.
	if grounded and _prev_speed > 4.0 and speed < 1.0:
		_comp.y += clampf(_prev_speed / 8.0, 0.4, 1.0) * 6.0
		if _prev_speed > 6.5:
			DustFx.puff(get_tree(), player.global_position, 0.35, player.body_scale, Vector3(player.velocity.x, 0, player.velocity.z) + fwd * -1.0)
	_prev_speed = speed
	# Upper body leads the turn: the chest already faces the heading while the hips catch up.
	var want_lead: float = 0.0
	if speed > 0.8 and grounded and not player.sliding and not player.mantling:
		var heading: float = atan2(-h.x, -h.y)
		want_lead = clampf(angle_difference(player.rotation.y, heading) * m.upper_body_lead, -m.upper_body_lead_max, m.upper_body_lead_max)
	lead_yaw = lerpf(lead_yaw, want_lead, 1.0 - exp(-16.0 * delta))


func _grounded() -> bool:
	if _local:
		return player.is_on_floor()
	# Remote bodies are not simulated here: ask the physics space for ground right under the feet.
	var from: Vector3 = player.global_position + Vector3.UP * 0.2
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.45, 1, [player.get_rid()])
	return not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _remote_landing(grounded: bool) -> void:
	if not grounded:
		_min_vy = minf(_min_vy, player.velocity.y)
	elif not _was_grounded:
		if -_min_vy > 2.0:
			_on_landed(-_min_vy)
		_min_vy = 0.0
	else:
		_min_vy = 0.0
	# Take-off seen from the replicated velocity: a jump-sized upward speed while (or just after) being grounded.
	var rising: bool = player.velocity.y > player.tuning.jump_velocity * 0.6
	if rising and not _was_rising and (grounded or _was_grounded):
		on_jump()
	_was_rising = rising


func _step(running: bool) -> void:
	var sc: float = player.body_scale
	_surface = _surface_under()
	var strength: float = (1.0 if running else 0.6) * clampf(pow(sc, 0.6), 0.5, 2.2)
	footstep.emit(_foot, _surface, strength)
	var dist: float = _listener_distance()
	if dist > MAX_AUDIBLE:
		return
	# Louder and deeper when Grown, quieter and higher when Shrunk; fades with distance for remote players.
	var vol: float = (-3.0 if running else -8.0) + 6.0 * log(maxf(sc, 0.2)) / log(2.0) - dist * 0.55
	if player.crouching:
		vol -= 6.0
	var pitch: float = clampf(pow(sc, -0.4), 0.6, 1.5) * randf_range(0.95, 1.05)
	Sfx.step(_surface, running, vol + (0.0 if _local else dist * 0.55), pitch, null if _local else player) # teammates: 3D at their feet (audio hook; the director does the falloff)
	if sprint_intensity > 0.5 and dist < 25.0:
		DustFx.puff(get_tree(), player.global_position, 0.2 + 0.2 * sprint_intensity, sc, -Vector3(player.velocity.x, 0, player.velocity.z))
	if sc >= STOMP_SCALE and dist < 25.0:
		CameraShake.add(0.16 * (1.0 - dist / 25.0) * clampf(sc / 2.5, 0.0, 1.0))
		DustFx.puff(get_tree(), player.global_position, 0.4, sc)


func _on_landed(fall_speed: float) -> void:
	var sc: float = player.body_scale
	var k: float = clampf((fall_speed - 2.0) / 22.0, 0.0, 1.0)
	_comp.y += Gait.landing_impulse(fall_speed, player.tuning)
	_stride_acc = 0.0
	_surface = _surface_under()
	var dist: float = _listener_distance()
	if dist < MAX_AUDIBLE:
		Sfx.land(_surface, -4.0 + 8.0 * k + 6.0 * log(maxf(sc, 0.2)) / log(2.0) - (dist * 0.55 if _local else 0.0), clampf(pow(sc, -0.4), 0.6, 1.5), null if _local else player)
	if fall_speed > 5.0:
		DustFx.puff(get_tree(), player.global_position, k, sc)
	if _local:
		if fall_speed >= HARD_LANDING:
			CameraShake.add(clampf(0.18 + (fall_speed - HARD_LANDING) / 40.0, 0.0, 0.6) * clampf(pow(sc, 0.5), 0.7, 1.6))
		player.camera_land_dip(clampf(fall_speed / 30.0, 0.0, 1.0) * 0.45 * sc)
		if sc >= STOMP_SCALE and fall_speed > 6.0:
			CameraShake.add(0.3)


func _on_slide() -> void:
	DustFx.puff(get_tree(), player.global_position, 0.5, player.body_scale, -Vector3(player.velocity.x, 0, player.velocity.z))


func _on_mantle(_h: float) -> void:
	_comp.y += 5.0
	DustFx.puff(get_tree(), player.global_position, 0.35, player.body_scale)


func _process(delta: float) -> void:
	var crew: CrewVisual = player.crew
	if crew == null or not crew.visible:
		return
	var m: MovementTuning = player.tuning
	# Leg compression: a damped spring (landing, stop settle, mantle) plus the jump push-off and the crouch.
	_comp = Gait.spring_step(_comp, 0.0, m.land_spring_freq, m.land_spring_damping, delta)
	_comp.x = clampf(_comp.x, -0.2, 1.0)
	_push = maxf(_push - delta, 0.0)
	var push_k: float = _push / maxf(m.jump_push_time, 0.001)
	var crouch_k: float = player.crouch_amount if not player.sliding else 0.0
	land_drop_part = maxf(_comp.x, 0.0) * m.land_drop
	crouch_drop_part = crouch_k * m.crouch_drop
	hips_drop = land_drop_part + push_k * push_k * m.jump_push_drop + crouch_drop_part
	# Step-up: the body snapped up a stair, the model catches up over about 0.1 s.
	_step_off = move_toward(_step_off * exp(-m.step_smooth_rate * delta), 0.0, 0.2 * delta)
	crew.scale = Vector3.ONE
	crew.position.y = -0.9 - _step_off / maxf(player.body_scale, 0.05)
	# Lean: into turns (roll, whole body: the feet are the pivot) and forward with speed and acceleration. Most of the
	# forward lean bends at the hips (CrewPose), only a little tilts the whole model, so the feet stay under the body.
	var v: Vector3 = player.velocity
	var speed: float = Vector2(v.x, v.z).length()
	var jog_k: float = clampf(speed / maxf(m.walk_speed, 0.1), 0.0, 1.0)
	var want_roll: float = clampf(_yaw_rate * 0.05 * clampf(speed / 6.0, 0.0, 1.5), -m.lean_max, m.lean_max)
	var want_pitch: float = -(0.04 * jog_k + m.sprint_pitch * sprint_intensity) - clampf(accel_fwd * m.accel_pitch, -0.14, 0.14)
	if not grounded:
		want_pitch *= 0.4
	var whole: float = m.lean_whole_body
	if player.sliding:
		want_pitch = 0.0 if crew.has_clip(&"slide") else 0.45 # the UAL slide clip already lies back
		whole = 1.0
	elif player.mantling:
		want_pitch = -0.25
		whole = 1.0
	var k: float = 1.0 - exp(-3.0 * delta / maxf(m.lean_smooth, 0.02))
	_lean_roll = lerpf(_lean_roll, want_roll, k)
	_lean_pitch = lerpf(_lean_pitch, want_pitch, k)
	crew.rotation = Vector3(_lean_pitch * whole, 0.0, _lean_roll - clampf(player.lean, -1.0, 1.0) * 0.25) # replicated Player.lean: tilt toward the lean side
	body_lean = Vector2(-_lean_pitch * whole, _lean_roll)
	# Torso: the rest of the lean, plus absorbing a landing and the push-off and the crouch bend.
	land_torso_part = maxf(_comp.x, 0.0) * m.land_torso
	crouch_torso_part = crouch_k * m.crouch_torso
	torso_pitch = -_lean_pitch * (1.0 - whole) + land_torso_part + push_k * 0.12 + crouch_torso_part
	# In the air: lean into the take-off while rising, open the arms for balance when falling.
	arm_raise = 0.0
	if not grounded and not player.mantling:
		var v0: float = m.jump_velocity * MovementTuning.jump_scale_for(player.body_scale)
		torso_pitch += 0.12 * clampf(v.y / maxf(v0, 0.1), 0.0, 1.0)
		arm_raise = m.fall_arm_raise * clampf(-v.y / 10.0, 0.0, 1.0)


func _listener_distance() -> float:
	if _local:
		return 0.0
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 0.0
	return cam.global_position.distance_to(player.global_position)


## Surface kind under the feet from the collider's `surface` meta or group (wood / metal / concrete / soft).
func _surface_under() -> StringName:
	var from: Vector3 = player.global_position + Vector3.UP * 0.2
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.6, 1, [player.get_rid()])
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return _surface
	return PlayerFeel.surface_of(hit["collider"] as Node)


static func surface_of(n: Node) -> StringName:
	var cur: Node = n
	for i: int in 3:
		if cur == null:
			break
		if cur.has_meta(&"surface"):
			return StringName(cur.get_meta(&"surface"))
		for g: StringName in [&"surface_wood", &"surface_metal", &"surface_soft"]:
			if cur.is_in_group(g):
				return StringName(String(g).substr(8))
		cur = cur.get_parent()
	return AudioRooms.default_surface() # concrete, unless the room (Level 1 audio_rooms.json) says otherwise
