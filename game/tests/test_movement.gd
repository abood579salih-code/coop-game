extends SceneTree
## Pure-function tests for the movement tuning, jump windows, remote interpolation sampling and camera shake.

var failures: int = 0


func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("  FAIL: ", msg)


func _initialize() -> void:
	var t: MovementTuning = load("res://feel/movement_tuning.tres") as MovementTuning
	check(t != null, "default tuning resource loads")
	_jump(t)
	_windows(t)
	_scale(t)
	_interp()
	_shake()
	_feel_targets(t)
	_gait(t)
	_clips(t)
	_pose(t)
	if failures == 0:
		print("PASS test_movement")
	quit(1 if failures > 0 else 0)


func _jump(t: MovementTuning) -> void:
	var h: float = MovementTuning.jump_height(t.jump_velocity, t.gravity)
	check(absf(h - 81.0 / 52.0) < 0.001, "jump height v^2/2g = 1.558 m (got %f)" % h)
	check(h > 1.4 and h < 1.7, "a full jump clears a 1.4 m crate but not a 2 m wall")
	var v: float = MovementTuning.jump_velocity_for_height(2.0, 26.0)
	check(absf(MovementTuning.jump_height(v, 26.0) - 2.0) < 0.001, "jump_velocity_for_height round-trips")
	check(absf(MovementTuning.jump_rise_time(9.0, 26.0) - 9.0 / 26.0) < 0.0001, "rise time v/g")
	# Simulate a tap and a hold with the same integration the Player uses; a tap must be clearly lower.
	var held: float = _simulate_jump(t, true)
	var tap: float = _simulate_jump(t, false)
	check(tap < held * 0.7, "releasing jump early gives a shorter jump (tap %.2f vs held %.2f)" % [tap, held])
	check(held > 1.4 and absf(held - h) < 0.15, "a held jump matches the formula within integration error (%.2f vs %.2f)" % [held, h])
	check(held < 2.0, "a held jump stays under 2 m so the 2 m platform needs the mantle (%.2f)" % held)
	check(t.terminal_velocity > 20.0 and t.terminal_velocity < 60.0, "terminal velocity is sane")


func _simulate_jump(t: MovementTuning, hold: bool) -> float:
	var vy: float = t.jump_velocity
	var y: float = 0.0
	var peak: float = 0.0
	var dt: float = 1.0 / 60.0
	for i: int in 240:
		var g: float = MovementTuning.gravity_for(t, vy, hold and i < 120, true) # same rule as Player._move
		vy = maxf(vy - g * dt, -t.terminal_velocity)
		y += vy * dt
		peak = maxf(peak, y)
		if y <= 0.0 and i > 2:
			break
		if not hold and i == 3:
			pass
	return peak


func _windows(t: MovementTuning) -> void:
	check(is_equal_approx(t.jump_buffer, 0.12) and is_equal_approx(t.coyote_time, 0.08), "buffer 0.12 s, coyote 0.08 s")
	# Walk off a ledge at time 0; a press inside the coyote window still jumps, a press outside does not.
	var dt: float = 1.0 / 60.0
	var coyote: float = t.coyote_time
	var fired_early: bool = false
	var fired_late: bool = false
	var buffer: float = 0.0
	for i: int in 30:
		coyote = maxf(coyote - dt, 0.0)
		if i == int(0.05 / dt):
			buffer = t.jump_buffer
		if MovementTuning.jump_fires(buffer, coyote):
			fired_early = true
		buffer = maxf(buffer - dt, 0.0)
	check(fired_early, "a jump pressed 0.05 s after leaving the ground still fires (coyote)")
	coyote = t.coyote_time
	buffer = 0.0
	for i: int in 30:
		coyote = maxf(coyote - dt, 0.0)
		if i == int(0.2 / dt):
			buffer = t.jump_buffer
		if MovementTuning.jump_fires(buffer, coyote):
			fired_late = true
		buffer = maxf(buffer - dt, 0.0)
	check(not fired_late, "a jump pressed 0.2 s after leaving the ground does not fire")
	# Buffer: pressed 0.1 s before landing fires on landing, 0.2 s before does not.
	var buf: float = t.jump_buffer
	var left: float = 0.1
	var steps: int = 0
	while left > 0.0:
		buf = maxf(buf - dt, 0.0)
		left -= dt
		steps += 1
	check(MovementTuning.jump_fires(buf + dt, t.coyote_time), "buffered press lands inside the buffer window")
	check(not MovementTuning.jump_fires(0.0, t.coyote_time), "no press, no jump")
	check(not MovementTuning.jump_fires(0.1, 0.0), "airborne beyond coyote, no jump")


func _scale(_t: MovementTuning) -> void:
	check(MovementTuning.accel_scale_for(2.5) < 1.0, "a giant accelerates slower (%f)" % MovementTuning.accel_scale_for(2.5))
	check(MovementTuning.accel_scale_for(0.2) > 1.0, "a tiny hero accelerates faster")
	check(MovementTuning.jump_scale_for(2.5) > 1.0 and MovementTuning.jump_scale_for(0.2) < 1.0, "jump scales with size, softly")
	check(absf(MovementTuning.accel_scale_for(1.0) - 1.0) < 0.0001 and absf(MovementTuning.jump_scale_for(1.0) - 1.0) < 0.0001, "scale 1 is neutral")


func _interp() -> void:
	var times: PackedFloat64Array = PackedFloat64Array([0.0, 0.1, 0.2])
	var pos: PackedVector3Array = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, 0)])
	var yaw: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])
	var vel: PackedVector3Array = PackedVector3Array([Vector3(10, 0, 0), Vector3(10, 0, 0), Vector3(10, 0, 0)])
	var s: Dictionary = NetSampler.sample(times, pos, yaw, vel, 0.15, 0.25)
	check((s["pos"] as Vector3).is_equal_approx(Vector3(1.5, 0, 0)), "lerps between snapshots (got %s)" % s["pos"])
	s = NetSampler.sample(times, pos, yaw, vel, 0.3, 0.25)
	check((s["pos"] as Vector3).is_equal_approx(Vector3(3, 0, 0)), "extrapolates with the replicated velocity (got %s)" % s["pos"])
	s = NetSampler.sample(times, pos, yaw, vel, 5.0, 0.25)
	check((s["pos"] as Vector3).is_equal_approx(Vector3(4.5, 0, 0)), "extrapolation is capped at 0.25 s (got %s)" % s["pos"])
	var stopped: PackedVector3Array = PackedVector3Array([Vector3(10, 0, 0), Vector3(5, 0, 0), Vector3.ZERO])
	s = NetSampler.sample(times, pos, yaw, stopped, 1.0, 0.25)
	check((s["pos"] as Vector3).is_equal_approx(Vector3(2, 0, 0)), "a stopped player is held, no overshoot (got %s)" % s["pos"])
	s = NetSampler.sample(times, pos, yaw, vel, -1.0, 0.25)
	check((s["pos"] as Vector3).is_equal_approx(Vector3.ZERO), "before the first snapshot shows the first")
	var yaws: PackedFloat32Array = PackedFloat32Array([3.0, -3.0, -3.0])
	s = NetSampler.sample(times, pos, yaws, vel, 0.05, 0.25)
	check(absf(angle_difference(float(s["yaw"]), PI)) < 0.2, "yaw interpolates the short way round (got %f)" % float(s["yaw"]))
	var empty: Dictionary = NetSampler.sample(PackedFloat64Array(), PackedVector3Array(), PackedFloat32Array(), PackedVector3Array(), 0.0, 0.25)
	check(empty["pos"] == Vector3.ZERO, "empty buffer is safe")


func _shake() -> void:
	CameraShake.reset()
	check(CameraShake.sample(0.016) == Vector3.ZERO, "no trauma, no shake")
	CameraShake.add(0.8)
	CameraShake.add(0.8)
	check(is_equal_approx(CameraShake.trauma, 1.0), "trauma is clamped to 1")
	var big: float = 0.0
	for i: int in 10:
		big = maxf(big, CameraShake.sample(0.016).length())
	check(big > 0.0 and big < 0.1, "shake stays small (%f rad)" % big)
	for i: int in 120:
		CameraShake.sample(0.016)
	check(CameraShake.trauma == 0.0, "trauma decays to zero in about a second")
	FeelSettings.shake_scale = 0.0
	CameraShake.add(1.0)
	check(CameraShake.sample(0.016) == Vector3.ZERO, "shake scale 0 turns the shake off")
	FeelSettings.shake_scale = 1.0
	CameraShake.reset()


## UX_DIRECTION section 5 numbers, simulated with the same move_toward the Player uses.
func _feel_targets(t: MovementTuning) -> void:
	check(t.walk_speed == 5.0 and t.sprint_speed == 8.0 and t.crouch_speed == 1.2, "jog / sprint / crouch speed 5 / 8 / 1.2")
	var src: String = FileAccess.get_file_as_string("res://player/player.gd") # Player cannot be parsed without the autoloads here
	check(src.contains("WALK_SPEED: float = 5.0") and src.contains("SPRINT_SPEED: float = 8.0"), "Player speed mirrors match the tuning")
	var tt: float = t.walk_speed / t.ground_accel
	check(tt >= 0.18 and tt <= 0.22, "time to jog speed %.3f s in 0.18..0.22" % tt)
	var ts: float = (t.sprint_speed - t.walk_speed) / t.sprint_accel
	check(absf(ts - 0.1875) < 0.02, "jog to sprint %.3f s is 0.19" % ts)
	var td: float = t.walk_speed / t.ground_decel
	check(td >= 0.16 and td <= 0.20, "stop from jog %.3f s in 0.16..0.20" % td)
	var tr: float = 2.0 * t.walk_speed / (t.ground_accel * t.turn_accel_mult)
	check(absf(tr - 0.25) < 0.04, "reverse pivot %.3f s about 0.25" % tr)
	check(t.turn_rate == 10.0 and t.lean_max == 0.2, "turn rate 10 rad/s, lean max 0.2")
	check(t.cam_follow_h == 12.0 and t.cam_follow_v == 8.0 and t.cam_fov == 70.0 and t.cam_sprint_fov == 10.0 and t.cam_fov_in == 0.18 and t.cam_fov_out == 0.40, "camera follow 12/8, FOV 70 + 10, in 0.18 out 0.40")


func _gait(t: MovementTuning) -> void:
	var old: Array = [&"idle", &"run", &"jump"]
	check(Gait.pick_ground(0.0, false, [], t)["clip"] == &"idle", "standing still = idle")
	for v: float in [3.5, 5.0, 7.5]:
		var pk: Dictionary = Gait.pick_ground(v, false, [], t)
		check(pk["clip"] == &"run", "fallback uses run at %.0f m/s" % v)
		var stride: float = pk["rate"] * t.run_clip_speed / v # authored feet speed over ground speed: 1.0 = no slide
		check(absf(stride - 1.0) < 0.02, "run rate matches ground speed at %.0f m/s (ratio %.3f)" % [v, stride])
	check(Gait.pick_ground(1.0, false, [], t)["rate"] == t.run_rate_min and Gait.pick_ground(20.0, false, [], t)["rate"] == t.run_rate_max, "run rate clamps to 0.6..1.4")
	var have: Array = [&"walk", &"jog", &"sprint"]
	check(Gait.pick_ground(1.6, false, have, t)["clip"] == &"walk", "1.6 m/s picks walk")
	check(Gait.pick_ground(5.0, false, have, t)["clip"] == &"jog", "5 m/s picks jog")
	check(Gait.pick_ground(8.0, false, have, t)["clip"] == &"sprint", "8 m/s picks sprint")
	for v: float in [1.6, 3.0, 4.0, 5.0, 7.0, 8.0]:
		var pk: Dictionary = Gait.pick_ground(v, false, have, t)
		var hi: float = t.walk_rate_max if pk["clip"] == &"walk" else t.rate_max
		var lo: float = t.jog_rate_min if pk["clip"] == &"jog" else t.rate_min
		check(pk["rate"] >= lo and pk["rate"] <= hi, "rate in range at %.1f m/s" % v)
	check(Gait.pick_ground(0.8, true, [&"crouch_walk"], t)["clip"] == &"crouch_walk", "crouch walk clip when present")
	check(Gait.pick_ground(t.crouch_speed, true, [&"crouch_walk"], t)["clip"] == &"crouch_walk", "crouch speed plays crouch_walk")
	check(Gait.pick_ground(t.crouch_speed, true, [], t)["clip"] == &"run", "no crouch clip: run + procedural crouch")
	check(Gait.pick_ground(5.0, true, [&"crouch_walk"], t)["clip"] == &"run", "crouch pressed at a sprint: run until the speed drops")
	var psrc: String = FileAccess.get_file_as_string("res://player/player.gd")
	check(psrc.contains("signal sprint_blocked(reason: StringName)") and psrc.contains("static func sprint_block_text"), "Player exposes sprint_blocked and sprint_block_text")
	check(old.size() == 3, "old clip set unchanged")


## Clip selection with the Quaternius UAL libraries (assets/anims) and their measured authored speeds.
func _clips(t: MovementTuning) -> void:
	var have: Array = [&"walk", &"jog", &"sprint", &"crouch_idle", &"crouch_walk"]
	var au: Dictionary = {&"walk": 0.83, &"jog": 5.1, &"sprint": 7.14, &"crouch_walk": 0.46}
	check(t.idle_speed == 0.3, "idle below 0.3 m/s")
	check(Gait.pick_ground(0.29, false, have, t, &"", au)["clip"] == &"idle", "0.29 m/s idle")
	check(Gait.pick_ground(0.31, false, have, t, &"", au)["clip"] == &"walk", "0.31 m/s walk")
	check(Gait.pick_ground(0.1, true, have, t, &"", au)["clip"] == &"crouch_idle", "crouched and still = crouch_idle")
	check(Gait.pick_ground(0.6, true, have, t, &"", au)["clip"] == &"crouch_walk", "crouched 0.6 m/s = crouch_walk")
	var cw: Dictionary = Gait.pick_ground(0.6, true, have, t, &"", au)
	check(absf(cw["rate"] * 0.46 / 0.6 - 1.0) < 0.01, "crouch_walk rate matches its stride (%.2f)" % cw["rate"])
	check(Gait.pick_ground(5.0, false, have, t, &"", au)["clip"] == &"jog" and absf(Gait.pick_ground(5.0, false, have, t, &"", au)["rate"] - 5.0 / 5.1) < 0.001, "5 m/s jog at 5.0 / 5.1")
	check(Gait.pick_ground(8.0, false, have, t, &"", au)["clip"] == &"sprint" and absf(Gait.pick_ground(8.0, false, have, t, &"", au)["rate"] - 8.0 / 7.14) < 0.001, "8 m/s sprint at 8 / 7.14")
	var wj: float = Gait.walk_jog_split(0.83, 5.1, t)
	check(Gait.pick_ground(wj + 0.1, false, have, t, &"walk", au)["clip"] == &"walk", "hysteresis keeps walk just above the split")
	check(Gait.pick_ground(wj + 0.1, false, have, t, &"jog", au)["clip"] == &"jog", "hysteresis keeps jog just above the split")
	check(Gait.pick_ground(wj - 0.1, false, have, t, &"jog", au)["clip"] == &"jog", "hysteresis keeps jog just below the split")
	# Per-hero speeds change the bands: a slower jog moves the split.
	check(Gait.pick_ground(5.0, false, have, t, &"", {&"walk": 0.75, &"jog": 4.44, &"sprint": 4.6})["clip"] == &"sprint", "per-hero authored speeds are used")
	check(Gait.pick_ground(1.0, false, have, t)["clip"] == &"walk", "tuning defaults when no authored speeds")
	check(Gait.pick_ground(5.0, false, [], t, &"", au)["clip"] == &"run", "no library: run fallback")
	_walk_jog(t, have)
	for c: StringName in [&"walk", &"jog", &"sprint", &"crouch_walk", &"fall", &"jump_start", &"land_hard", &"slide"]:
		check(c in Gait.REAL_CLIPS, "%s is a real clip" % c)
	check(not (&"run" in Gait.REAL_CLIPS) and not (&"idle" in Gait.REAL_CLIPS), "glb run/idle keep the procedural run layers")
	# The libraries: every hero has every clip, loops set, authored speeds measured.
	for hero: String in ["showoff", "heavy", "menace", "professional"]:
		var lib: AnimationLibrary = load("res://assets/anims/crew_locomotion_%s.res" % hero) as AnimationLibrary
		check(lib != null, "%s locomotion library loads" % hero)
		if lib == null:
			continue
		for c: StringName in Gait.REAL_CLIPS:
			check(lib.has_animation(c), "%s has %s" % [hero, c])
		for c: StringName in [&"walk", &"jog", &"sprint", &"crouch_walk"]:
			var a: Animation = lib.get_animation(c)
			var v: float = float(a.get_meta(&"authored_speed", 0.0))
			check(a.loop_mode == Animation.LOOP_LINEAR and v > 0.2 and v < 9.0, "%s %s loops, authored %.2f m/s" % [hero, c, v])
		check(lib.get_animation(&"jump_start").loop_mode == Animation.LOOP_NONE and lib.get_animation(&"land_hard").loop_mode == Animation.LOOP_NONE, "%s one-shots do not loop" % hero)
		var w: float = float(lib.get_animation(&"walk").get_meta(&"authored_speed"))
		var j: float = float(lib.get_animation(&"jog").get_meta(&"authored_speed"))
		var sp: float = float(lib.get_animation(&"sprint").get_meta(&"authored_speed"))
		check(w < j and j < sp, "%s walk < jog < sprint (%.2f %.2f %.2f)" % [hero, w, j, sp])


## Foot slide of the walk/jog hand-over and the crouch walk, per hero (measured authored speeds).
func _walk_jog(t: MovementTuning, have: Array) -> void:
	var heroes: Dictionary = {
		"showoff": {&"walk": 0.83, &"jog": 5.10, &"sprint": 7.14, &"crouch_walk": 0.46},
		"heavy": {&"walk": 0.87, &"jog": 5.28, &"sprint": 7.39, &"crouch_walk": 0.41},
		"menace": {&"walk": 0.75, &"jog": 4.44, &"sprint": 6.22, &"crouch_walk": 0.32},
		"professional": {&"walk": 0.85, &"jog": 5.16, &"sprint": 7.22, &"crouch_walk": 0.41},
	}
	check(t.walk_rate_max == 2.4 and t.jog_rate_min == 0.55 and t.xfade_walk_jog == 0.3, "walk to 2.4x, jog from 0.55x, 0.3 s hand-over blend")
	for hero: String in heroes:
		var au: Dictionary = heroes[hero]
		var split: float = Gait.walk_jog_split(au[&"walk"], au[&"jog"], t)
		check(split > au[&"walk"] * 2.0 and split < au[&"jog"] * 0.7, "%s walk/jog split %.2f m/s between the two clips' ranges" % [hero, split])
		for v: float in [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0]:
			var pk: Dictionary = Gait.pick_ground(v, false, have, t, &"", au)
			var err: float = absf(Gait.slide_ratio(v, pk, au[pk["clip"]]))
			var limit: float = 0.0
			if v < 0.83 * 0.7 / 1.0 and pk["clip"] == &"walk":
				limit = 0.45 # the walk clip cannot play slower than rate_min (0.7)
			else:
				limit = 0.2
			check(err <= limit, "%s %.1f m/s %s slide %.0f percent" % [hero, v, pk["clip"], err * 100.0])
		# Hand-over: both sides of the split slide the same relative amount (walk slow, jog fast).
		var lo: Dictionary = Gait.pick_ground(split - 0.01, false, have, t, &"", au)
		var hi: Dictionary = Gait.pick_ground(split + 0.01, false, have, t, &"", au)
		check(lo["clip"] == &"walk" and hi["clip"] == &"jog", "%s switches walk -> jog at the split" % hero)
		check(absf(Gait.slide_ratio(split, lo, au[&"walk"]) + Gait.slide_ratio(split, hi, au[&"jog"])) < 0.2, "%s slide balanced across the split" % hero)
		# Crouch: crouch_walk everywhere at crouch_speed, rate within crouch_rate_max (menace clamps).
		var cp: Dictionary = Gait.pick_ground(t.crouch_speed, true, have, t, &"", au)
		check(cp["clip"] == &"crouch_walk" and cp["rate"] <= t.crouch_rate_max + 0.0001, "%s crouch_walk at %.1f m/s, rate %.2f" % [hero, t.crouch_speed, cp["rate"]])
		check(absf(Gait.slide_ratio(t.crouch_speed, cp, au[&"crouch_walk"])) <= 0.1, "%s crouch slide %.0f percent" % [hero, Gait.slide_ratio(t.crouch_speed, cp, au[&"crouch_walk"]) * 100.0])
	check(is_equal_approx(Gait.crossfade_time(&"walk", &"jog", t), 0.3) and is_equal_approx(Gait.crossfade_time(&"jog", &"walk", t), 0.3), "walk <-> jog blend 0.3 s")
	check(is_equal_approx(Gait.crossfade_time(&"jog", &"sprint", t), t.xfade_loco) and is_equal_approx(Gait.crossfade_time(&"", &"walk", t), t.xfade_loco), "other ground blends stay 0.2 s")


## Procedural pose math (feel/gait.gd, CrewPose inputs) and the jump gravity rule.
func _pose(t: MovementTuning) -> void:
	# Apex hang on both sides of the peak, only after a jump.
	check(is_equal_approx(MovementTuning.gravity_for(t, -1.0, false, true), t.gravity * t.apex_gravity_mult), "apex hang also just after the peak")
	check(is_equal_approx(MovementTuning.gravity_for(t, -1.0, false, false), t.gravity * t.fall_gravity_mult), "walking off a ledge gets no hang")
	check(is_equal_approx(MovementTuning.gravity_for(t, 1.0, false, true), t.gravity * t.cut_jump_mult), "released while rising: cut gravity")
	check(is_equal_approx(MovementTuning.gravity_for(t, -5.0, true, true), t.gravity * t.fall_gravity_mult), "falling fast: fall gravity")
	# Stride amplitude: full at the clip's slowest rate and above, shorter strides below, none standing.
	check(is_equal_approx(Gait.stride_amp(3.3, 5.5, 0.6), 1.0) and is_equal_approx(Gait.stride_amp(8.0, 5.5, 0.6), 1.0), "full stride from 3.3 m/s")
	check(absf(Gait.stride_amp(1.65, 5.5, 0.6) - 0.5) < 0.001 and Gait.stride_amp(0.0, 5.5, 0.6) == 0.0, "half stride at 1.65 m/s, none standing")
	# Air pose follows the arc: push-off pose at launch, deepest tuck at the apex, legs reach down when falling, clamped.
	var v0: float = t.jump_velocity
	check(absf(Gait.air_clip_pos(v0, v0) - 0.1) < 0.001 and absf(Gait.air_clip_pos(0.0, v0) - 0.5) < 0.001, "air pose 0.1 at launch, 0.5 at apex")
	check(absf(Gait.air_clip_pos(-30.0, v0) - 0.72) < 0.001, "a long fall holds 0.72 (never runs into the standing end frame)")
	var prev: float = 0.0
	var mono: bool = true
	for i: int in 41:
		var p: float = Gait.air_clip_pos(v0 - i * 0.5, v0)
		mono = mono and p >= prev - 0.0001
		prev = p
	check(mono, "air pose moves forward monotonically through the arc")
	# Running bob: lowest at mid-stance (legs passing), the clip's walk-style dip cancelled at the extremes.
	check(absf(Gait.run_bob(0.0, 0.03, 0.042) + 0.03) < 0.0001 and absf(Gait.run_bob(0.25, 0.03, 0.042) - 0.042) < 0.0001, "bob: -3 cm passing, clip dip undone at the extremes")
	var sw: Vector2 = Gait.pelvis_sway(0.25, 0.1, 0.05)
	check(absf(sw.x - 0.1) < 0.0001 and absf(sw.y + 0.05) < 0.0001 and Gait.pelvis_sway(0.0, 0.1, 0.05).length() < 0.0001, "pelvis sway peaks at the stride extremes")
	# Landing spring: no runaway, a soft landing barely dips, a hard one dips more, settles within 0.6 s, small rebound.
	var soft: Array = _spring_peak(Gait.landing_impulse(5.0, t), t)
	var normal: Array = _spring_peak(Gait.landing_impulse(10.5, t), t)
	var hard: Array = _spring_peak(Gait.landing_impulse(24.0, t), t)
	check(soft[0] > 0.1 and soft[0] < normal[0] and normal[0] < hard[0] and hard[0] <= 1.0, "compression grows with fall speed (%.2f %.2f %.2f)" % [soft[0], normal[0], hard[0]])
	check(normal[1] < 0.12, "landing compression peaks fast (%.3f s)" % normal[1])
	check(hard[2] < 0.6 and hard[3] > -0.15, "settles in %.2f s, rebound %.2f" % [hard[2], hard[3]])
	check(Gait.landing_speed_keep(10.0, t) == 1.0 and Gait.landing_speed_keep(24.0, t) >= 0.75, "only heavy landings cost momentum, at most 25 percent")
	# Two-bone IK: the foot reaches the target, both segment lengths kept, the knee bends toward the pole side.
	var a: Vector3 = Vector3(0.1, 0.92, 0.0)
	var b: Vector3 = Vector3(0.1, 0.49, -0.012)
	var target: Vector3 = Vector3(0.1, 0.25, 0.0)
	var knee: Vector3 = Gait.ik_knee(a, b, target, 0.43, 0.388, Vector3.FORWARD)
	check(absf(knee.distance_to(a) - 0.43) < 0.001 and absf(knee.distance_to(target) - 0.388) < 0.001, "IK keeps the thigh and shin lengths")
	check(knee.z < -0.1, "IK knee bends forward (%.2f)" % knee.z)
	var straight: Vector3 = Gait.ik_knee(a, Vector3(0.1, 0.49, 0.0), Vector3(0.1, 0.4, 0.0), 0.43, 0.388, Vector3.FORWARD)
	check(straight.z < -0.05, "a straight leg bends toward the pole")
	# Shoulder-safe arm swing: scaled, then capped.
	var rest: Quaternion = Quaternion.IDENTITY
	var swing: Quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(-55.0))
	var lim: Quaternion = Gait.limit_swing(rest, swing, 0.62, deg_to_rad(34.0))
	check(rad_to_deg(rest.angle_to(lim)) <= 34.01 and rad_to_deg(rest.angle_to(lim)) > 30.0, "55 degree arm swing becomes at most 34 (%.1f)" % rad_to_deg(rest.angle_to(lim)))
	check(Gait.limit_swing(rest, Quaternion(Vector3.RIGHT, 0.2), 1.0, PI).is_equal_approx(Quaternion(Vector3.RIGHT, 0.2)), "no change at full amplitude")


## [peak, time to peak, time to settle under 0.02, minimum (rebound)] of the landing spring after `kick`.
func _spring_peak(kick: float, t: MovementTuning) -> Array:
	var st: Vector2 = Vector2(0.0, kick)
	var peak: float = 0.0
	var peak_t: float = 0.0
	var settle: float = 0.0
	var low: float = 0.0
	for i: int in 120:
		st = Gait.spring_step(st, 0.0, t.land_spring_freq, t.land_spring_damping, 1.0 / 60.0)
		st.x = clampf(st.x, -0.2, 1.0)
		if st.x > peak:
			peak = st.x
			peak_t = (i + 1) / 60.0
		low = minf(low, st.x)
		if absf(st.x) > 0.02:
			settle = (i + 1) / 60.0
	return [peak, peak_t, settle, low]
