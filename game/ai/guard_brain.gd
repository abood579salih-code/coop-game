class_name GuardBrain
extends RefCounted
## One guard's whole mind: patrol, suspicion and the state machine. No nodes, no physics, no networking,
## so it runs in unit tests and costs a few vector ops per tick. GuardManager owns and drives these on the host.

enum State { PATROL, INVESTIGATE, CHASE, SEARCH, RETURN, STUNNED }

signal bark(bark_id: StringName)
signal state_changed(new_state: int)
signal spotted(peer_id: int) ## a chase started
signal caught(peer_id: int)

var id: StringName
var display_name: String = ""
var cfg: GuardConfig

# Synced to clients (see GuardManager snapshot).
var pos: Vector3
var yaw: float = 0.0
var state: int = State.PATROL
var suspicion: float = 0.0

# Patrol data.
var route: PackedVector3Array = PackedVector3Array()
var waits: PackedFloat32Array = PackedFloat32Array()
var patrol_speed: float = 2.0
var home_pos: Vector3
var home_yaw: float = 0.0
var sweep_rad: float = 0.0     ## static guards look left-right by this much in total
var sweep_period: float = 6.0
var blind_period: float = 0.0  ## e.g. Doorman Dale sneezes every 30 s...
var blind_time: float = 0.0    ## ...and sees nothing for 2 s
var likes: Array = []          ## lure kinds this guard lingers at twice as long (e.g. &"snack")

var target_id: int = -1
var last_known: Vector3

# Combat (host only, see GuardManager.damage_guard). hp is locked at 0 while knocked_out; wakeup refills WAKE_HP.
const MAX_HP: float = 40.0
const WAKE_HP: float = 20.0
var hp: float = MAX_HP
var knocked_out: bool = false

var _wp: int = 0
var _wait_left: float = 0.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _dest: Vector3
var _need_path: bool = false
var _quiet_t: float = 0.0
var _lose_t: float = 0.0
var _state_t: float = 0.0
var _stun_left: float = 0.0
var _after_stun: int = State.PATROL
var _repath_t: float = 0.0
var _clock: float = 0.0
var _blind_clock: float = 0.0
var _blind_left: float = 0.0
var _bark_cd: float = 0.0
var _target_flags: int = 0
var _linger: float = 0.0
var _search_yaw: float = 0.0

func _init(p_cfg: GuardConfig = null) -> void:
	cfg = p_cfg if p_cfg != null else GuardConfig.new()

## Fill from a dictionary made by GuardData.defs_from_level (or by hand).
func configure(def: Dictionary) -> GuardBrain:
	id = StringName(def.get("id", "guard"))
	display_name = String(def.get("name", id))
	pos = def.get("pos", Vector3.ZERO)
	home_pos = pos
	route = def.get("route", PackedVector3Array())
	waits = def.get("waits", PackedFloat32Array())
	if waits.size() != route.size():
		waits.resize(route.size())
	patrol_speed = float(def.get("speed", 2.0))
	home_yaw = deg_to_rad(float(def.get("facing_deg", 180.0)))
	sweep_rad = deg_to_rad(float(def.get("sweep_deg", 0.0)))
	sweep_period = maxf(0.1, float(def.get("sweep_period", 6.0)))
	blind_period = float(def.get("blind_period", 0.0))
	blind_time = float(def.get("blind_time", 0.0))
	likes = def.get("likes", [])
	yaw = home_yaw
	if route.size() > 0:
		_wp = 0
		_set_dest(route[0])
		var look: Vector3 = route[1 % route.size()] - pos
		if look.length_squared() > 0.01:
			yaw = atan2(-look.x, -look.z)
	return self

## Stand guard at `at` (looking `facing_deg`, sweeping a little) instead of patrolling: the getaway posts of level 01.
## A chasing guard finishes the chase first, then walks to the post.
func assign_post(at: Vector3, facing_deg: float, sweep_deg: float = 50.0) -> void:
	route = PackedVector3Array()
	waits = PackedFloat32Array()
	home_pos = at
	home_yaw = deg_to_rad(facing_deg)
	sweep_rad = deg_to_rad(sweep_deg)
	if state != State.CHASE and state != State.STUNNED:
		_enter(State.RETURN)

## Blind the guard for `seconds` (smoke, flame wall). Never shortens an existing blind.
func blind(seconds: float) -> void:
	_blind_left = maxf(_blind_left, seconds)

func is_blind() -> bool:
	return _blind_left > 0.0 or state == State.STUNNED

# --- perception (call at ~10 Hz) ---------------------------------------------

## targets: Array of GuardTarget. los: Callable(eye: Vector3, point: Vector3, target: GuardTarget) -> bool, or an
## empty Callable for "always clear". dt is the time since this guard's last sense call.
func sense(targets: Array, dt: float, alarm: int, los: Callable) -> void:
	if is_blind():
		return
	var eye: Vector3 = pos + Vector3(0.0, cfg.eye_height, 0.0)
	var best: GuardTarget = null
	var best_gain: float = 0.0
	var best_score: float = 0.0
	var heard: float = 0.0
	var heard_pos: Vector3
	for t: GuardTarget in targets:
		var g: float = GuardPerception.vision_gain(cfg, pos, yaw, t, alarm)
		if g > 0.0 and (not los.is_valid() or los.call(eye, t.pos + Vector3(0.0, t.height * 0.8, 0.0), t)):
			var score: float = g + (1000.0 if t.id == target_id else 0.0) # stick with the current chase target
			if score > best_score:
				best_score = score
				best_gain = g
				best = t
		else:
			var h: float = GuardPerception.hearing_gain(cfg, pos, t)
			if h > heard:
				heard = h
				heard_pos = t.pos

	if best != null:
		_quiet_t = 0.0
		_lose_t = 0.0
		last_known = best.pos
		_target_flags = best.flags
		if state == State.CHASE:
			target_id = best.id
			if _flat_dist2(pos, best.pos) <= cfg.catch_range * cfg.catch_range:
				_catch(best)
			return
		suspicion = minf(1.0, suspicion + best_gain * dt)
		if suspicion >= 1.0:
			_start_chase(best)
		elif suspicion >= cfg.investigate_at:
			_start_investigate(best.pos, &"huh")
	elif state == State.CHASE:
		_lose_t += dt
		if _lose_t >= cfg.chase_memory:
			if _target_flags & GuardTarget.PHASED:
				_say(&"lost_phase", true)
			elif _target_flags & GuardTarget.SHRUNK:
				_say(&"lost_shrunk", true)
			else:
				_say(&"lost", true)
			target_id = -1
			suspicion = cfg.investigate_at
			_enter(State.SEARCH)
	elif heard > 0.0:
		_quiet_t = 0.0
		if suspicion < cfg.hear_cap:
			suspicion = minf(cfg.hear_cap, suspicion + heard * dt)
		last_known = heard_pos
		if suspicion >= cfg.investigate_at:
			_start_investigate(heard_pos, &"heard")
	else:
		_quiet_t += dt
		if _quiet_t > cfg.decay_delay and suspicion > 0.0:
			suspicion = maxf(0.0, suspicion - cfg.decay_rate * dt)

## A one-off sound (smashed case, dropped prize, Grow lifting a shutter). strength 0..1 is added to suspicion.
func hear_noise(at: Vector3, strength: float) -> void:
	if state == State.CHASE or state == State.STUNNED:
		return
	_quiet_t = 0.0
	suspicion = maxf(suspicion, minf(0.9, suspicion + strength))
	last_known = at
	if suspicion >= cfg.investigate_at:
		_start_investigate(at, &"heard_noise")

## Something worth walking over to (Doodled donut, a door that was not there). linger = seconds spent staring.
func notice_lure(at: Vector3, kind: StringName, linger: float) -> bool:
	if state == State.CHASE or state == State.STUNNED:
		return false
	_linger = linger * (2.0 if likes.has(kind) else 1.0)
	var bark_id: StringName = StringName("lure_" + String(kind))
	_say(bark_id if GuardBarks.count(bark_id) > 0 else &"lure", true)
	state = State.RETURN # force a fresh INVESTIGATE even if already investigating something else
	_start_investigate(at, &"")
	return true

## Two heroes traded places with Swap. A guard chasing either of them does a double take.
func on_swap(peer_a: int, peer_b: int) -> void:
	if target_id != -1 and (target_id == peer_a or target_id == peer_b):
		_say(&"swap", true)
		_stun(cfg.double_take_time, State.CHASE)

func stun(seconds: float) -> void:
	_stun(seconds, State.RETURN if state != State.CHASE else State.CHASE)

## Take damage. Returns true only on the hit that knocks the guard out (hp 0, stunned `ko_seconds` and blind, cannot catch).
## A knocked-out guard ignores further damage. A hit makes a calm guard walk over to `from` (the shooter).
func take_damage(amount: float, from: Vector3, ko_seconds: float = 25.0) -> bool:
	if knocked_out or amount <= 0.0:
		return false
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		knocked_out = true
		_stun(ko_seconds, State.RETURN)
		return true
	if state == State.PATROL or state == State.RETURN or state == State.SEARCH or state == State.INVESTIGATE:
		suspicion = maxf(suspicion, cfg.investigate_at + 0.1)
		last_known = from
		_start_investigate(from, &"heard_noise")
	return false

# --- movement (call every physics tick) --------------------------------------

## nav: Callable(from: Vector3, to: Vector3) -> PackedVector3Array, or empty for straight lines.
func move(dt: float, alarm: int, nav: Callable) -> void:
	_clock += dt
	_state_t += dt
	if _bark_cd > 0.0:
		_bark_cd -= dt
	if _blind_left > 0.0:
		_blind_left -= dt
	var boost: float = cfg.alarm_speed_mult if alarm >= 1 else 1.0
	match state:
		State.STUNNED:
			_stun_left -= dt
			if _stun_left <= 0.0:
				if knocked_out:
					knocked_out = false
					hp = WAKE_HP
					suspicion = 0.0
				_enter(_after_stun)
		State.PATROL:
			if blind_period > 0.0:
				_blind_clock += dt
				if _blind_clock >= blind_period:
					_blind_clock = 0.0
					_blind_left = blind_time
					_say(&"sneeze", true)
			if route.is_empty():
				var target_yaw: float = home_yaw
				if sweep_rad > 0.0:
					target_yaw += sin(_clock * TAU / sweep_period) * sweep_rad * 0.5
				yaw = lerp_angle(yaw, target_yaw, minf(1.0, cfg.turn_rate * dt))
			elif _wait_left > 0.0:
				_wait_left -= dt
			elif _walk(dt, patrol_speed * boost, nav):
				_wait_left = waits[_wp]
				_wp = (_wp + 1) % route.size()
				_set_dest(route[_wp])
		State.INVESTIGATE:
			if _walk(dt, patrol_speed * cfg.investigate_speed_mult * boost, nav):
				_enter(State.SEARCH)
		State.CHASE:
			_repath_t -= dt
			if _repath_t <= 0.0 and _flat_dist2(_dest, last_known) > 0.25:
				_set_dest(last_known)
				_repath_t = cfg.repath_interval
			_walk(dt, cfg.chase_speed * boost, nav)
		State.SEARCH:
			yaw = _search_yaw + sin(_state_t * 2.2) * 1.1
			if _state_t >= maxf(cfg.search_time, _linger):
				_linger = 0.0
				_say(&"gave_up")
				_enter(State.RETURN)
		State.RETURN:
			if _walk(dt, patrol_speed * boost, nav):
				_say(&"back_to_work")
				_enter(State.PATROL)

# --- internals ---------------------------------------------------------------

func _start_investigate(at: Vector3, bark_id: StringName) -> void:
	if state == State.INVESTIGATE:
		if _flat_dist2(_dest, at) > 1.0:
			_set_dest(at)
		return
	if bark_id != &"":
		_say(bark_id)
	_enter(State.INVESTIGATE)
	_set_dest(at)

func _start_chase(t: GuardTarget) -> void:
	target_id = t.id
	suspicion = 1.0
	if t.flags & GuardTarget.DISGUISED:
		_say(&"spotted_disguise", true)
	elif t.flags & GuardTarget.GROWN:
		_say(&"spotted_grown", true)
	elif t.flags & GuardTarget.SHRUNK:
		_say(&"spotted_shrunk", true)
	elif t.flags & GuardTarget.PHASED:
		_say(&"spotted_phase", true)
	elif t.flags & GuardTarget.STRETCHED:
		_say(&"spotted_stretch", true)
	else:
		_say(&"spotted", true)
	spotted.emit(t.id)
	_stun(cfg.reaction_time, State.CHASE)

func _catch(t: GuardTarget) -> void:
	_say(&"caught", true)
	caught.emit(t.id)
	target_id = -1
	suspicion = 0.0
	_stun(cfg.gloat_time, State.RETURN)

func _stun(seconds: float, then: int) -> void:
	_after_stun = then
	_stun_left = seconds
	_set_state(State.STUNNED)

func _enter(new_state: int) -> void:
	match new_state:
		State.CHASE:
			_lose_t = 0.0
			_repath_t = 0.0
			_set_dest(last_known)
		State.SEARCH:
			_search_yaw = yaw
		State.RETURN:
			_set_dest(route[_wp] if route.size() > 0 else home_pos)
		State.PATROL:
			_wait_left = 0.0
	_set_state(new_state)

func _set_state(new_state: int) -> void:
	_state_t = 0.0
	if new_state != state:
		state = new_state
		state_changed.emit(new_state)

func _set_dest(at: Vector3) -> void:
	_dest = at
	_need_path = true

## Moves along the path. Returns true on arrival.
func _walk(dt: float, speed: float, nav: Callable) -> bool:
	if _need_path:
		_need_path = false
		_path_i = 0
		if nav.is_valid():
			_path = nav.call(pos, _dest)
		else:
			_path = PackedVector3Array([_dest])
	var step: float = speed * dt
	while _path_i < _path.size():
		var p: Vector3 = _path[_path_i]
		var dx: float = p.x - pos.x
		var dz: float = p.z - pos.z
		var d: float = sqrt(dx * dx + dz * dz)
		if d <= step:
			pos.x = p.x
			pos.z = p.z
			step -= d
			_path_i += 1
		else:
			pos.x += dx / d * step
			pos.z += dz / d * step
			yaw = lerp_angle(yaw, atan2(-dx, -dz), minf(1.0, cfg.turn_rate * dt))
			return false
	return true

func _say(bark_id: StringName, force: bool = false) -> void:
	if not force and _bark_cd > 0.0:
		return
	_bark_cd = cfg.bark_cooldown
	bark.emit(bark_id)

static func _flat_dist2(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return dx * dx + dz * dz
