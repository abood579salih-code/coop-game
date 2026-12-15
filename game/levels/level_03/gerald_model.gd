class_name GeraldModel extends RefCounted
## Pure-logic model of Gerald the sleeping kaiju (level 03): the noise meter and the lean (tilt).
## No nodes, no autoloads. Call step(dt) every physics tick, add_noise() when something is loud.
## Design choices: stir tier also runs the lean machine (3 deg); the snore cycle starts at t=0
## (inhale 0..6 s west, exhale 6..12 s east, flat until 40 s) with a sine envelope;
## sedation_bonus lowers the stir and shift thresholds (wake stays at 100).

const TIERS: Array[StringName] = [&"calm", &"stir", &"shift", &"wake"]
const RING: int = 16
const WINDOW_S: float = 10.0
const P_IDLE: int = 0
const P_IN: int = 1
const P_HOLD: int = 2
const P_OUT: int = 3
const P_COOL: int = 4

var noise: float = 0.0
var tier: StringName = &"calm"
var lean_dir: Vector2 = Vector2.ZERO
var lean_deg: float = 0.0
var locked_until: float = 0.0
var sedation_bonus: float = 0.0
var time: float = 0.0
var woke_this_step: bool = false

var centre: Vector3 = Vector3(43.0, 0.0, 19.0)
var stir_at: float = 35.0
var shift_at: float = 65.0
var wake_at: float = 100.0
var wake_drop_to: float = 60.0
var decay_per_s: float = 1.0
var decay_delay_s: float = 3.0
var ramp_in: float = 2.0
var hold_s: float = 8.0
var ramp_out: float = 3.0
var cooldown_s: float = 6.0
var max_calm: float = 2.0
var max_stir: float = 3.0
var max_shift: float = 8.0
var max_wake: float = 18.0
var snore_period: float = 40.0
var inhale_s: float = 6.0
var inhale_deg: float = 2.0
var exhale_s: float = 6.0
var exhale_deg: float = 2.0

var _quiet_t: float = 0.0
var _ring_t: PackedFloat32Array = PackedFloat32Array()
var _ring_amt: PackedFloat32Array = PackedFloat32Array()
var _ring_pos: PackedVector3Array = PackedVector3Array()
var _ring_head: int = 0
var _phase: int = P_IDLE
var _phase_t: float = 0.0
var _target_deg: float = 0.0
var _axis: Vector2 = Vector2.ZERO
var _force_dir: Vector2 = Vector2.ZERO
var _force_deg: float = 0.0
var _force_len: float = 0.0
var _force_start: float = 0.0
var _force_end: float = -1.0
var _buf: PackedByteArray = PackedByteArray()


func _init() -> void:
	_ring_t.resize(RING)
	_ring_amt.resize(RING)
	_ring_pos.resize(RING)
	_ring_t.fill(-1000.0)
	_buf.resize(5)


## Reads thresholds, decay, timing, tier angles and the snore cycle (defaults if keys are missing).
func configure(noise_cfg: Dictionary, tilt_cfg: Dictionary, centre_pos: Vector3) -> GeraldModel:
	centre = centre_pos
	var th: Dictionary = noise_cfg.get("thresholds", {})
	stir_at = float(th.get("stir", 35.0))
	shift_at = float(th.get("shift", 65.0))
	wake_at = float(th.get("wake", 100.0))
	decay_per_s = float(noise_cfg.get("decay_per_s", 1.0))
	decay_delay_s = float(noise_cfg.get("decay_delay_s", 3.0))
	var tm: Dictionary = tilt_cfg.get("timing_s", {})
	ramp_in = maxf(0.01, float(tm.get("ramp_in", 2.0)))
	hold_s = float(tm.get("hold", 8.0))
	ramp_out = maxf(0.01, float(tm.get("ramp_out", 3.0)))
	cooldown_s = float(tm.get("cooldown", 6.0))
	for t in tilt_cfg.get("tiers", []):
		var d: Dictionary = t
		var deg: float = float(d.get("max_deg", 0.0))
		match String(d.get("id", "")):
			"calm": max_calm = deg
			"stir": max_stir = deg
			"shift": max_shift = deg
			"wake": max_wake = deg
	var sc: Dictionary = tilt_cfg.get("snore_cycle", {})
	snore_period = maxf(1.0, float(sc.get("period_s", 40.0)))
	inhale_s = maxf(0.01, float(sc.get("inhale_s", 6.0)))
	inhale_deg = float(sc.get("inhale_deg", 2.0))
	exhale_s = maxf(0.01, float(sc.get("exhale_s", 6.0)))
	exhale_deg = float(sc.get("exhale_deg", 2.0))
	return self


## Adds noise (clamped 0..100) heard at world position `at`. Negative amounts only lower the meter.
## Ignored while the meter is locked.
func add_noise(amount: float, at: Vector3) -> void:
	if time < locked_until:
		return
	noise = clampf(noise + amount, 0.0, 100.0)
	if amount <= 0.0:
		return
	_quiet_t = 0.0
	_ring_t[_ring_head] = time
	_ring_amt[_ring_head] = amount
	_ring_pos[_ring_head] = at
	_ring_head = (_ring_head + 1) % RING


## Pins the meter to `value` and ignores adds, decay and waking until `seconds` have passed.
func lock_noise(value: float, seconds: float) -> void:
	noise = clampf(value, 0.0, 100.0)
	locked_until = time + seconds
	tier = _tier_for(noise)


## Scripted roll: overrides everything for `seconds` (ramps in/out inside that span).
func force_lean(dir: Vector2, deg: float, seconds: float) -> void:
	_force_dir = dir.normalized()
	_force_deg = deg
	_force_len = maxf(0.01, seconds)
	_force_start = time
	_force_end = time + _force_len


func step(dt: float) -> void:
	woke_this_step = false
	var old_quiet: float = _quiet_t
	time += dt
	_quiet_t += dt
	var locked: bool = time < locked_until
	if not locked:
		var decaying: float = _quiet_t - maxf(decay_delay_s, old_quiet)
		if decaying > 0.0:
			noise = maxf(0.0, noise - decaying * decay_per_s)
	tier = _tier_for(noise)
	if not locked and noise >= wake_at:
		woke_this_step = true
		tier = &"wake"
		noise = wake_drop_to
		_start_lean(max_wake)
	if _phase == P_IDLE and (tier == &"shift" or tier == &"stir"):
		_start_lean(max_shift if tier == &"shift" else max_stir)
	elif tier == &"shift" and _target_deg < max_shift and _phase != P_IDLE:
		_start_lean(max_shift) # noise climbed from stir to shift mid-lean: the lean grows, it does not wait it out
	_advance_lean(dt)
	_compose()


## True during the snore inhale window (gill open).
func is_inhaling() -> bool:
	return fmod(time, snore_period) < inhale_s


## Down vector tilted toward the low side; always unit length.
func gravity_vector() -> Vector3:
	var r: float = deg_to_rad(lean_deg)
	return Vector3(lean_dir.x * sin(r), -cos(r), lean_dir.y * sin(r))


func slide_dir() -> Vector2:
	return lean_dir


## 5 bytes: noise u8, tier u8, lean deg*10 u16 (little endian), dir index u8 (0 flat, 1 e, 2 w, 3 n, 4 s).
func encode() -> PackedByteArray:
	var d10: int = clampi(roundi(lean_deg * 10.0), 0, 65535)
	_buf[0] = clampi(roundi(noise), 0, 100)
	_buf[1] = maxi(0, TIERS.find(tier))
	_buf[2] = d10 & 0xFF
	_buf[3] = (d10 >> 8) & 0xFF
	_buf[4] = _dir_index(lean_dir)
	return _buf


func decode(bytes: PackedByteArray) -> void:
	if bytes.size() < 5:
		return
	noise = float(bytes[0])
	tier = TIERS[clampi(bytes[1], 0, 3)]
	lean_deg = float(bytes[2] | (bytes[3] << 8)) / 10.0
	match bytes[4]:
		1: lean_dir = Vector2(1, 0)
		2: lean_dir = Vector2(-1, 0)
		3: lean_dir = Vector2(0, -1)
		4: lean_dir = Vector2(0, 1)
		_: lean_dir = Vector2.ZERO


func _dir_index(d: Vector2) -> int:
	if d.x > 0.5: return 1
	if d.x < -0.5: return 2
	if d.y < -0.5: return 3
	if d.y > 0.5: return 4
	return 0


func _tier_for(n: float) -> StringName:
	if n >= wake_at: return &"wake"
	if n >= shift_at - sedation_bonus: return &"shift"
	if n >= stir_at - sedation_bonus: return &"stir"
	return &"calm"


## Dominant axis of (amount-weighted noise position in the last 10 s) - centre; ZERO if none.
func _loudest_dir() -> Vector2:
	var sum: Vector3 = Vector3.ZERO
	var w: float = 0.0
	for i in RING:
		if time - _ring_t[i] <= WINDOW_S:
			sum += _ring_pos[i] * _ring_amt[i]
			w += _ring_amt[i]
	if w <= 0.0:
		return Vector2.ZERO
	var d: Vector3 = sum / w - centre
	if absf(d.x) < 0.001 and absf(d.z) < 0.001:
		return Vector2.ZERO
	if absf(d.x) >= absf(d.z):
		return Vector2(signf(d.x), 0.0)
	return Vector2(0.0, signf(d.z))


func _start_lean(deg: float) -> void:
	var d: Vector2 = _loudest_dir()
	if d == Vector2.ZERO:
		return
	var head_start: float = 0.0
	if _phase != P_IDLE and _phase != P_COOL and d == _axis:
		head_start = ramp_in * clampf(lean_deg / deg, 0.0, 1.0)
	_axis = d
	_target_deg = deg
	_phase = P_IN
	_phase_t = head_start


func _advance_lean(dt: float) -> void:
	if _phase == P_IDLE:
		return
	_phase_t += dt
	for i in 4:
		if _phase == P_IN and _phase_t >= ramp_in:
			_phase_t -= ramp_in
			_phase = P_HOLD
		elif _phase == P_HOLD and _phase_t >= hold_s:
			_phase_t -= hold_s
			_phase = P_OUT
		elif _phase == P_OUT and _phase_t >= ramp_out:
			_phase_t -= ramp_out
			_phase = P_COOL
		elif _phase == P_COOL and _phase_t >= cooldown_s:
			_phase_t = 0.0
			_phase = P_IDLE
		else:
			break


func _compose() -> void:
	if time < _force_end:
		var e: float = time - _force_start
		var ri: float = minf(ramp_in, _force_len * 0.4)
		var ro: float = minf(ramp_out, _force_len * 0.4)
		var k: float = 1.0
		if e < ri:
			k = e / ri
		elif e > _force_len - ro:
			k = (_force_len - e) / ro
		lean_deg = _force_deg * smoothstep(0.0, 1.0, k)
		lean_dir = _force_dir
	elif _phase >= P_IN and _phase <= P_OUT:
		var f: float = 1.0
		if _phase == P_IN:
			f = _phase_t / ramp_in
		elif _phase == P_OUT:
			f = 1.0 - _phase_t / ramp_out
		lean_deg = _target_deg * smoothstep(0.0, 1.0, f)
		lean_dir = _axis
	else:
		var p: float = fmod(time, snore_period)
		if p < inhale_s:
			lean_deg = inhale_deg * sin(PI * p / inhale_s)
			lean_dir = Vector2(-1, 0)
		elif p < inhale_s + exhale_s:
			lean_deg = exhale_deg * sin(PI * (p - inhale_s) / exhale_s)
			lean_dir = Vector2(1, 0)
		else:
			lean_deg = 0.0
	if lean_deg < 0.001:
		lean_deg = 0.0
		lean_dir = Vector2.ZERO
