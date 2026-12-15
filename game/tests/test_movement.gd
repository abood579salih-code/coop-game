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
		var g: float = t.gravity
		if vy < 0.0:
			g *= t.fall_gravity_mult
		elif vy > 0.0 and not (hold and i < 120):
			g *= t.cut_jump_mult
		elif absf(vy) < t.apex_speed:
			g *= t.apex_gravity_mult
		vy = maxf(vy - g * dt, -t.terminal_velocity)
		y += vy * dt
		peak = maxf(peak, y)
		if y <= 0.0 and i > 2:
			break
		if not hold and i == 3:
			pass
	return peak


func _windows(t: MovementTuning) -> void:
	check(is_equal_approx(t.jump_buffer, 0.12) and is_equal_approx(t.coyote_time, 0.12), "buffer and coyote are 0.12 s")
	# Walk off a ledge at time 0; a press inside the coyote window still jumps, a press outside does not.
	var dt: float = 1.0 / 60.0
	var coyote: float = t.coyote_time
	var fired_early: bool = false
	var fired_late: bool = false
	var buffer: float = 0.0
	for i: int in 30:
		coyote = maxf(coyote - dt, 0.0)
		if i == int(0.08 / dt):
			buffer = t.jump_buffer
		if MovementTuning.jump_fires(buffer, coyote):
			fired_early = true
		buffer = maxf(buffer - dt, 0.0)
	check(fired_early, "a jump pressed 0.08 s after leaving the ground still fires (coyote)")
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
	check(MovementTuning.jump_fires(buf + dt, t.coyote_time), "buffered press lands inside the 0.12 s window")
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
