class_name EventDirector
extends Node
## Level event director (docs/design/STEALTH_HEIST_V2.md, Events). Host-authoritative: only the host ticks and schedules; every peer
## runs the cosmetics (lights, markers, sound) through RPCs on this node (same path everywhere: added by Level01Stealth.install).
## 2-3 events per run, never while the alarm is up, 25 s apart, the first no earlier than 60 s in. Each event: 20 s of warning (one held
## banner line), a world tell, the effect, then an "All clear." line. Nodes spawned for an event are all freed when it ends.
## Test helper: --event=<name> forces that event, warning 2 s, starting at 5 s (and nothing else after it).

const NODE_NAME: String = "EventDirector"

const POWER_CUT: StringName = &"power_cut"
const SHIFT_CHANGE: StringName = &"shift_change"
const VIP_WALK: StringName = &"vip_walk"
const FIRE_DRILL: StringName = &"fire_drill"
const NIGHT_DOG: StringName = &"night_dog"
const POOL: Array[StringName] = [POWER_CUT, SHIFT_CHANGE, VIP_WALK, FIRE_DRILL, NIGHT_DOG]

const FIRST_AT: float = 60.0      ## s into the round before a warning may start
const SPACING: float = 25.0       ## s between the end of one event and the warning of the next
const WARNING_S: float = 20.0
const MAX_EVENTS: int = 3
const FORCED_AT: float = 5.0
const FORCED_WARNING_S: float = 2.0
const ALL_CLEAR: String = "All clear."

## Warning line (held) per event. Max 8 words each.
const WARN_LINES: Dictionary = {
	&"power_cut": "Generator is struggling.",
	&"shift_change": "Shift change in twenty seconds.",
	&"vip_walk": "A donor tour is crossing the atrium.",
	&"fire_drill": "Fire drill. Guards muster in the atrium.",
	&"night_dog": "Handler's on the floor.",
}
## Line when the effect starts (only the blackout has one).
const START_LINES: Dictionary = {&"power_cut": "Lights out."}
const DURATIONS: Dictionary = {
	&"power_cut": 20.0, &"shift_change": 6.0, &"vip_walk": 40.0, &"fire_drill": 30.0, &"night_dog": 30.0,
}

# Level geometry (world metres, ground floor y 0; atrium = cols 14-25, rows 1-18 = x 29..51, z 3..37).
const ATRIUM_CENTRE: Vector3 = Vector3(40.0, 0.0, 20.0)
const VIP_ROUTE: Array[Vector3] = [Vector3(31, 0, 20), Vector3(49, 0, 20), Vector3(49, 0, 8), Vector3(31, 0, 8)]
const VIP_SPEED: float = 1.6
const VIP_SIGHT: float = 10.0
const VIP_HALF_FOV_DEG: float = 50.0
const DOG_SPEED: float = 6.0
const DOG_PICK_EVERY: float = 3.0
const DOG_SENSE: float = 14.0
const DOG_BITE: float = 1.5
const MUSTER_REISSUE: float = 5.0
const SYNC_HZ: float = 10.0

const POWER_VIEW_MULT: float = 0.6
const POWER_FOV_MULT: float = 0.75
const DIM_FRACTION: float = 0.2

enum Phase { IDLE, WARN, ACTIVE }

var event_seed: int = 0
var forced_event: StringName = &""

var _phase: Phase = Phase.IDLE
var _elapsed: float = 0.0
var _last_end: float = -1000.0
var _used: Array[StringName] = []
var _target_count: int = 2
var _current: StringName = &""
var _t: float = 0.0              ## time in the current phase
var _warn_for: float = WARNING_S

# Host simulation state
var _vip_pos: Array[Vector3] = []
var _vip_wp: Array[int] = []
var _vip_seen: bool = false
var _dog_pos: Vector3 = Vector3.ZERO
var _dog_target: Vector3 = Vector3.INF
var _dog_pick_t: float = 0.0
var _dog_bit: bool = false
var _muster_t: float = 0.0
var _sync_t: float = 0.0
var _saved_cfgs: Array[Dictionary] = [] ## {"cfg", "view", "fov"}

# Every-peer cosmetics
var _actors: Node3D
var _markers: Array[Node3D] = []
var _targets: Array[Vector3] = []
var _lights: Dictionary = {}     ## Light3D -> original energy
var _tween: Tween


# --- pure scheduler (unit tested) --------------------------------------------------------------------------------------

## The event to warn about now, or &"" if none may start. Never while alarm_level >= 1, never before FIRST_AT, never inside SPACING
## of `last_end`, never one already in `used`, never beyond MAX_EVENTS. Deterministic for a given seed and `used`.
static func next_event(rng_seed: int, elapsed: float, last_end: float, alarm_level: int, used: Array) -> StringName:
	if alarm_level >= 1 or elapsed < FIRST_AT or elapsed - last_end < SPACING or used.size() >= MAX_EVENTS:
		return &""
	var left: Array[StringName] = []
	for id: StringName in POOL:
		if not used.has(id):
			left.append(id)
	if left.is_empty():
		return &""
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed * 31 + used.size() * 7919 + 17
	return left[rng.randi() % left.size()]


static func warning_line(id: StringName) -> String:
	return String(WARN_LINES.get(id, ""))


static func word_count(text: String) -> int:
	return text.split(" ", false).size()


# --- host tick ---------------------------------------------------------------------------------------------------------------

func _ready() -> void:
	add_to_group(&"event_director")
	if not multiplayer.is_server():
		set_physics_process(false)
		return
	if Cli.has("no-events"): # scenario tests that must not see a power cut / event banner
		set_physics_process(false)
		return
	if event_seed == 0:
		event_seed = Cli.get_int("run-seed", randi())
	_target_count = 2 + (absi(event_seed) % 2)
	if Cli.has("event"):
		var want: StringName = StringName(Cli.get_value("event"))
		if POOL.has(want):
			forced_event = want


func _physics_process(delta: float) -> void:
	_elapsed += delta
	match _phase:
		Phase.IDLE:
			_tick_idle()
		Phase.WARN:
			_t += delta
			if _alarm() >= 1 and forced_event == &"":
				_abort()
			elif _t >= _warn_for:
				_start_effect()
		Phase.ACTIVE:
			_t += delta
			_tick_effect(delta)
			if _t >= float(DURATIONS.get(_current, 10.0)):
				_finish()


func _tick_idle() -> void:
	if forced_event != &"":
		if _elapsed >= FORCED_AT:
			_begin_warning(forced_event, FORCED_WARNING_S)
			forced_event = &""
			_target_count = 0
		return
	if _used.size() >= _target_count:
		return
	var ev: StringName = next_event(event_seed, _elapsed, _last_end, _alarm(), _used)
	if ev != &"":
		_begin_warning(ev, WARNING_S)


func _begin_warning(id: StringName, warn_s: float) -> void:
	_current = id
	_used.append(id)
	_phase = Phase.WARN
	_t = 0.0
	_warn_for = warn_s
	_say(warning_line(id), true)


func _abort() -> void:
	_clear_line()
	_phase = Phase.IDLE
	_last_end = _elapsed
	_current = &""


func _start_effect() -> void:
	_phase = Phase.ACTIVE
	_t = 0.0
	_clear_line()
	if START_LINES.has(_current):
		_say(String(START_LINES[_current]), false)
	_rpc_begin.rpc(_current)
	match _current:
		POWER_CUT:
			_host_power_cut(true)
		SHIFT_CHANGE:
			_host_shift_change()
		VIP_WALK:
			_host_vip_start()
		FIRE_DRILL:
			_muster_t = 0.0
		NIGHT_DOG:
			_host_dog_start()


func _finish() -> void:
	match _current:
		POWER_CUT:
			_host_power_cut(false)
	_rpc_end.rpc()
	_say(ALL_CLEAR, false)
	_phase = Phase.IDLE
	_last_end = _elapsed
	_current = &""


func _tick_effect(delta: float) -> void:
	match _current:
		FIRE_DRILL:
			_muster_t -= delta
			if _muster_t <= 0.0:
				_muster_t = MUSTER_REISSUE
				_muster_guards()
		VIP_WALK:
			_tick_vip(delta)
		NIGHT_DOG:
			_tick_dog(delta)


# --- host: banner ----------------------------------------------------------------------------------------------------------------

func _say(text: String, hold: bool) -> void:
	if text == "":
		return
	var n: StealthEvents = get_tree().get_first_node_in_group(&"stealth_events") as StealthEvents
	if n != null and n.is_inside_tree():
		n.announce.rpc(text, hold)
	else:
		EventBanner.post(text, hold)


func _clear_line() -> void:
	var n: StealthEvents = get_tree().get_first_node_in_group(&"stealth_events") as StealthEvents
	if n != null and n.is_inside_tree():
		n.clear_hold.rpc()
	else:
		var b: EventBanner = EventBanner.instance()
		if b != null:
			b.clear()


func _guards() -> GuardManager:
	return get_tree().get_first_node_in_group(&"guard_manager") as GuardManager


func _alarm() -> int:
	var g: Node = get_tree().root.get_node_or_null("Game")
	return int(g.get("alarm_level")) if g != null else 0


func _raise_alarm(at_least: int) -> void:
	var g: Node = get_tree().root.get_node_or_null("Game") # autoload, looked up by name so this script compiles without it
	if g != null and _alarm() < at_least:
		g.call("set_alarm_level", at_least)


func _players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Node3D = n as Node3D
		if p != null and p.is_inside_tree():
			out.append(p)
	return out


# --- host: effects ---------------------------------------------------------------------------------------------------------------

## Narrower guard view while the lights are down. Reduces each distinct GuardConfig once and restores it afterwards.
## (Security cameras: none exist as nodes; the terminal's camera wall is pip-driven and deliberately left alone.)
func _host_power_cut(on: bool) -> void:
	if on:
		_saved_cfgs.clear()
		var gm: GuardManager = _guards()
		if gm == null:
			return
		var seen: Array[GuardConfig] = []
		for b: GuardBrain in gm.brains:
			if b.cfg != null and not seen.has(b.cfg):
				seen.append(b.cfg)
		if gm.config != null and not seen.has(gm.config):
			seen.append(gm.config)
		for c: GuardConfig in seen:
			_saved_cfgs.append({"cfg": c, "view": c.view_range, "fov": c.fov_deg})
			c.view_range *= POWER_VIEW_MULT
			c.fov_deg *= POWER_FOV_MULT
	else:
		for s: Dictionary in _saved_cfgs:
			var c: GuardConfig = s["cfg"] as GuardConfig
			if c != null:
				c.view_range = float(s["view"])
				c.fov_deg = float(s["fov"])
		_saved_cfgs.clear()


## Pairs of routed patrol guards on the same floor trade routes and head for the other's first waypoint. If there are no pairs,
## every patrolling guard is paused (stun) in a staggered way, as if checking a watch.
func _host_shift_change() -> void:
	var gm: GuardManager = _guards()
	if gm == null:
		return
	var routed: Array[GuardBrain] = []
	for b: GuardBrain in gm.brains:
		if not b.knocked_out and b.state == GuardBrain.State.PATROL and not b.route.is_empty():
			routed.append(b)
	var swapped: int = 0
	var used_ids: Array[StringName] = []
	for i: int in routed.size():
		var a: GuardBrain = routed[i]
		if used_ids.has(a.id):
			continue
		for j: int in range(i + 1, routed.size()):
			var c: GuardBrain = routed[j]
			if used_ids.has(c.id) or absf(a.pos.y - c.pos.y) > 3.0:
				continue
			var r: PackedVector3Array = a.route
			var w: PackedFloat32Array = a.waits
			a.route = c.route
			a.waits = c.waits
			c.route = r
			c.waits = w
			for g: GuardBrain in [a, c]:
				g._wp = 0
				g._wait_left = 0.0
				g._set_dest(g.route[0])
			used_ids.append(a.id)
			used_ids.append(c.id)
			swapped += 1
			break
	if swapped == 0:
		var k: int = 0
		for b: GuardBrain in gm.brains:
			if not b.knocked_out and b.state == GuardBrain.State.PATROL:
				get_tree().create_timer(0.4 * float(k)).timeout.connect(func() -> void: b.stun(2.0))
				k += 1


func _muster_guards() -> void:
	var gm: GuardManager = _guards()
	if gm == null:
		return
	for b: GuardBrain in gm.brains:
		if b.knocked_out or absf(b.pos.y - ATRIUM_CENTRE.y) > 3.0:
			continue
		var d: Vector3 = b.pos - ATRIUM_CENTRE
		d.y = 0.0
		if d.length() > 3.0:
			b.hear_noise(ATRIUM_CENTRE, 0.9)


func _host_vip_start() -> void:
	_vip_seen = false
	_vip_pos = [VIP_ROUTE[0], VIP_ROUTE[0] + Vector3(-3.0, 0, 0)]
	_vip_wp = [1, 1]


func _tick_vip(delta: float) -> void:
	var players: Array[Node3D] = _players()
	for i: int in _vip_pos.size():
		var to: Vector3 = VIP_ROUTE[_vip_wp[i] % VIP_ROUTE.size()] - _vip_pos[i]
		var dist: float = to.length()
		var step: float = VIP_SPEED * delta
		var dir: Vector3 = to / maxf(dist, 0.001)
		if dist <= step:
			_vip_pos[i] += to
			_vip_wp[i] = (_vip_wp[i] + 1) % VIP_ROUTE.size()
		else:
			_vip_pos[i] += dir * step
		if not _vip_seen and sees_player(_vip_pos[i], dir, players):
			_vip_seen = true
			_raise_alarm(2)
			_say("Spotted by the donors.", false)
	_sync(delta, _vip_pos)


## Simple VIP sight: a player within VIP_SIGHT m (flat), on the same floor, inside the cone around `facing`.
static func sees_player(at: Vector3, facing: Vector3, players: Array) -> bool:
	for n: Variant in players:
		var p: Node3D = n as Node3D
		if p == null or absf(p.global_position.y - at.y) > 3.0:
			continue
		var d: Vector3 = p.global_position - at
		d.y = 0.0
		var len: float = d.length()
		if len > VIP_SIGHT:
			continue
		if len < 0.5 or d.normalized().dot(Vector3(facing.x, 0.0, facing.z).normalized()) >= cos(deg_to_rad(VIP_HALF_FOV_DEG)):
			return true
	return false


func _host_dog_start() -> void:
	_dog_pos = ATRIUM_CENTRE + Vector3(0, 0, 8.0)
	_dog_target = Vector3.INF
	_dog_pick_t = 0.0
	_dog_bit = false


func _tick_dog(delta: float) -> void:
	_dog_pick_t -= delta
	if _dog_pick_t <= 0.0:
		_dog_pick_t = DOG_PICK_EVERY
		_dog_target = Vector3.INF
		var best: float = DOG_SENSE
		for p: Node3D in _players():
			if absf(p.global_position.y - _dog_pos.y) > 3.0:
				continue
			var d: float = Vector2(p.global_position.x - _dog_pos.x, p.global_position.z - _dog_pos.z).length()
			if d <= best and not bool(p.get("muted")): # "muted" is not a Player property today: null reads false
				best = d
				_dog_target = Vector3(p.global_position.x, _dog_pos.y, p.global_position.z)
	if _dog_target != Vector3.INF:
		var to: Vector3 = _dog_target - _dog_pos
		if to.length() <= DOG_BITE:
			if not _dog_bit:
				_dog_bit = true
				var gm: GuardManager = _guards()
				if gm != null:
					gm.shot_noise(_dog_pos)
				_raise_alarm(mini(_alarm() + 1, 2))
			_dog_target = Vector3.INF
		else:
			_dog_pos += to.normalized() * minf(DOG_SPEED * delta, to.length())
	_sync(delta, [_dog_pos])


func _sync(delta: float, positions: Array) -> void:
	_sync_t -= delta
	if _sync_t > 0.0:
		return
	_sync_t = 1.0 / SYNC_HZ
	var packed: PackedVector3Array = PackedVector3Array()
	for v: Variant in positions:
		packed.append(v as Vector3)
	_rpc_sync.rpc(packed)


# --- RPCs: every peer ----------------------------------------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _rpc_begin(id: StringName) -> void:
	_free_actors()
	match id:
		POWER_CUT:
			_lights_flicker_and_dim()
			_tell(&"alarm_denied")
		SHIFT_CHANGE:
			_tell(&"alarm_chirp")
		VIP_WALK:
			_actors = Node3D.new()
			_actors.name = "EventActors"
			add_child(_actors)
			for i: int in 2:
				_add_marker(VIP_ROUTE[0] + Vector3(-3.0 * float(i), 0, 0), Color(0.85, 0.7, 0.2), Vector2(0.4, 1.8), false)
		FIRE_DRILL:
			_tell(&"alarm_chirp")
		NIGHT_DOG:
			_actors = Node3D.new()
			_actors.name = "EventActors"
			add_child(_actors)
			_add_marker(ATRIUM_CENTRE + Vector3(0, 0, 8.0), Color(0.25, 0.2, 0.18), Vector2(0.25, 0.9), true)
			_tell(&"alarm_chirp")


@rpc("authority", "call_remote", "unreliable")
func _rpc_sync(positions: PackedVector3Array) -> void:
	_targets.clear()
	for v: Vector3 in positions:
		_targets.append(v)


@rpc("authority", "call_local", "reliable")
func _rpc_end() -> void:
	_free_actors()
	_lights_restore()


func _process(delta: float) -> void:
	# Clients smooth toward the 10 Hz positions; the host sets them directly.
	for i: int in mini(_markers.size(), _targets.size()):
		var m: Node3D = _markers[i]
		if is_instance_valid(m):
			m.global_position = m.global_position.lerp(_targets[i], minf(1.0, delta * 12.0))


func _add_marker(at: Vector3, color: Color, size: Vector2, lying: bool) -> void:
	var m: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = size.x
	cap.height = size.y
	m.mesh = cap
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	_actors.add_child(m)
	m.global_position = at + Vector3(0, size.y * 0.5 if not lying else size.x, 0)
	if lying:
		m.rotation_degrees = Vector3(0, 0, 90)
	_markers.append(m)
	_targets.append(at)


func _free_actors() -> void:
	_markers.clear()
	_targets.clear()
	if _actors != null and is_instance_valid(_actors):
		_actors.queue_free()
	_actors = null


func _tell(id: StringName) -> void:
	if Sfx.available():
		Sfx.play(id)


## Two flickers, then dim to DIM_FRACTION until the end. Local, on every peer.
func _lights_flicker_and_dim() -> void:
	_lights_restore()
	for n: Node in get_tree().get_nodes_in_group(ElementInteractable.LIGHTS_GROUP):
		var l: Light3D = n as Light3D
		if l != null and l.light_energy > 0.05:
			_lights[l] = l.light_energy
	if _lights.is_empty():
		return
	_tween = create_tween()
	_tween.set_parallel(false)
	for _i: int in 2:
		_tween.tween_callback(_set_lights.bind(0.0))
		_tween.tween_interval(0.12)
		_tween.tween_callback(_set_lights.bind(1.0))
		_tween.tween_interval(0.18)
	_tween.tween_callback(_set_lights.bind(DIM_FRACTION))


func _set_lights(fraction: float) -> void:
	for l: Variant in _lights.keys():
		if is_instance_valid(l):
			(l as Light3D).light_energy = float(_lights[l]) * fraction


func _lights_restore() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_set_lights(1.0)
	_lights.clear()


func _exit_tree() -> void:
	if not _lights.is_empty():
		_lights_restore()
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_host_power_cut(false)
