class_name GuardManager
extends Node
## Runs every guard in the level. Add ONE of these at the same node path on every peer (it uses RPCs), then call
## setup() / setup_from_level() on every peer with the same data. Only the host thinks; clients get a 6-byte-per-guard
## snapshot at 10 Hz plus bark events, and interpolate. See README.md in this folder.

signal bark(guard_id: StringName, bark_id: StringName, line: String) ## every peer: play VO / show subtitle
signal guard_state_changed(guard_id: StringName, state: int)         ## every peer
signal player_spotted(guard_id: StringName, peer_id: int)            ## host only: a chase started
signal player_caught(guard_id: StringName, peer_id: int)             ## host only: guard reached the hero
signal guard_hit(guard_id: StringName, hp: float, from_peer: int)    ## host only: a shot or element damaged a guard
signal guard_down(guard_id: StringName, from_peer: int)              ## host only: hp reached 0, guard knocked out

@export var sense_hz: float = 10.0          ## ARCHITECTURE.md: vision at 10 Hz, not every frame
@export var snapshot_hz: float = 10.0
@export_flags_3d_physics var los_mask: int = 1 ## physics layers that block sight
@export var spawn_agents: bool = true       ## create the gray-box GuardAgent bodies
@export var agent_scene: PackedScene        ## optional replacement body (root needs GuardAgent's methods)
@export var players_root: NodePath = ^"../Players" ## where the default target provider finds Player nodes

var config: GuardConfig = GuardConfig.new()
var alarm_level: int = 0                    ## host: set from Game.alarm_level_changed
var brains: Array[GuardBrain] = []
var agents: Array[Node3D] = []
var nav: GuardNav
## Callable() -> Array of GuardTarget. Replace to feed power flags properly (see README).
var target_provider: Callable = _default_targets
## Callable(eye: Vector3, point: Vector3, target: GuardTarget) -> bool.
var los_func: Callable = _default_los

var _index: Dictionary = {} # guard id -> index
var _next_sense: PackedFloat32Array = PackedFloat32Array()
var _targets: Array = []
var _target_pool: Dictionary = {}
var _lures: Array = []
var _snap_t: float = 0.0
var _last_snap: PackedByteArray = PackedByteArray()
var _force_snap_t: float = 0.0
var _net_pos: PackedVector3Array = PackedVector3Array()
var _net_yaw: PackedFloat32Array = PackedFloat32Array()
var _ray: PhysicsRayQueryParameters3D
var _nav_call: Callable = Callable()
## Idle chatter: host-only timers. A patrolling guard with nothing on screen speaks about every IDLE_PERIOD s.
## Each guard starts IDLE_STAGGER s later than the one before so they never sync.
const IDLE_PERIOD: float = 25.0
const IDLE_STAGGER: float = 4.0
const BARK_HOLD: float = 3.0 ## matches GuardAgent speech bubble time
var bark_lines: Object = preload("res://ai/guard_barks.gd") ## swappable in tests; must offer personal_line for idle chatter to run
var _idle_t: PackedFloat32Array = PackedFloat32Array()
var _bark_hold: PackedFloat32Array = PackedFloat32Array()

# --- setup -------------------------------------------------------------------

func setup_from_level(level: Dictionary) -> void:
	setup(GuardData.defs_from_level(level), GuardNav.from_level(level))

func setup(defs: Array, p_nav: GuardNav = null) -> void:
	clear()
	nav = p_nav
	_nav_call = nav.path if nav != null else Callable()
	var n: int = defs.size()
	_next_sense.resize(n)
	_net_pos.resize(n)
	_net_yaw.resize(n)
	_idle_t.resize(n)
	_bark_hold.resize(n)
	for i: int in n:
		var b: GuardBrain = GuardBrain.new(config).configure(defs[i])
		brains.append(b)
		_index[b.id] = i
		_next_sense[i] = (1.0 / sense_hz) * float(i) / float(n) # spread guards over the 10 Hz window
		_net_pos[i] = b.pos
		_net_yaw[i] = b.yaw
		_idle_t[i] = IDLE_PERIOD + IDLE_STAGGER * float(i)
		b.bark.connect(_on_brain_bark.bind(i))
		b.state_changed.connect(_on_brain_state.bind(i))
		b.spotted.connect(_on_brain_spotted.bind(i))
		b.caught.connect(_on_brain_caught.bind(i))
		if spawn_agents:
			var a: Node3D = agent_scene.instantiate() if agent_scene != null else GuardAgent.new()
			a.name = "Guard_%s" % b.id
			a.position = b.pos
			a.rotation.y = b.yaw
			add_child(a)
			if a.has_method(&"set_config"):
				a.call(&"set_config", config)
			if a.has_method(&"set_show_cone"):
				a.call(&"set_show_cone", bool(defs[i].get("show_cone", true)))
			if a.has_method(&"set_los_mask"):
				a.call(&"set_los_mask", los_mask)
			agents.append(a)

func clear() -> void:
	for a: Node3D in agents:
		a.queue_free()
	agents.clear()
	brains.clear()
	_index.clear()
	_lures.clear()
	_last_snap = PackedByteArray()

func get_guard(guard_id: StringName) -> GuardBrain:
	return brains[_index[guard_id]] if _index.has(guard_id) else null

func is_host() -> bool:
	return not multiplayer.has_multiplayer_peer() or multiplayer.is_server()

# --- host API: things the rest of the game tells the guards ------------------

## One-off sound. radius in metres, strength 0..1 (0.4 = "go and look", 0.9 = "run over there").
func emit_noise(at: Vector3, radius: float, strength: float = 0.5) -> void:
	for b: GuardBrain in brains:
		if absf(b.pos.y - at.y) <= config.max_height_diff and b.pos.distance_squared_to(at) <= radius * radius:
			b.hear_noise(at, strength)

## A thing guards walk over to when they SEE it: kind &"snack", &"door" (Doodle), or anything else.
func add_lure(at: Vector3, kind: StringName, linger: float = 6.0, lifetime: float = 30.0) -> void:
	_lures.append({"pos": at, "kind": kind, "linger": linger, "left": lifetime, "seen": {}})

## Call when Swap trades two heroes' places.
func notify_swap(peer_a: int, peer_b: int) -> void:
	for b: GuardBrain in brains:
		b.on_swap(peer_a, peer_b)

func stun_guard(guard_id: StringName, seconds: float) -> void:
	var b: GuardBrain = get_guard(guard_id)
	if b != null:
		b.stun(seconds)

## Combat (host only). Hit points live on the brain (hp / knocked_out). Returns true if this hit knocked the guard out.
## from_pos is where the shooter stood: the guard walks over to look. Emits guard_hit, and guard_down at 0 hp.
func damage_guard(guard_id: StringName, amount: float, from_peer: int, from_pos: Vector3 = Vector3.INF, kind: StringName = &"hit") -> bool:
	var b: GuardBrain = get_guard(guard_id)
	if b == null or not is_host():
		return false
	var look_at: Vector3 = b.pos if from_pos == Vector3.INF else from_pos
	var down: bool = b.take_damage(amount, look_at, KO_SECONDS)
	guard_hit.emit(guard_id, b.hp, from_peer)
	if down:
		guard_down.emit(guard_id, from_peer)
	var i: int = _index[guard_id]
	if i < agents.size():
		_apply_hit_fx(i, b.hp / GuardBrain.MAX_HP, down, kind)
	if multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty():
		_rpc_hit.rpc(i, b.hp / GuardBrain.MAX_HP, down, kind)
	return down

# --- statuses (host only) -----------------------------------------------------

const BURN_DPS: float = 5.0
const BURN_TICK: float = 0.25 ## burn damage is applied in chunks this long so signals and RPCs stay cheap
## guard id -> {"burn_left", "burn_acc", "burn_from" (peer), "burn_pos", "stagger"}; host only.
var statuses: Dictionary = {}

func get_status(guard_id: StringName) -> Dictionary:
	return statuses.get(guard_id, {})

## Burning: BURN_DPS for `seconds` (refreshes, never stacks). A knocked-out guard cannot burn.
func apply_burn(guard_id: StringName, seconds: float, from_peer: int, from_pos: Vector3 = Vector3.INF) -> void:
	var b: GuardBrain = get_guard(guard_id)
	if b == null or not is_host() or b.knocked_out:
		return
	var st: Dictionary = statuses.get(guard_id, {})
	st["burn_left"] = maxf(float(st.get("burn_left", 0.0)), seconds)
	st["burn_acc"] = float(st.get("burn_acc", 0.0))
	st["burn_from"] = from_peer
	st["burn_pos"] = from_pos
	statuses[guard_id] = st

func apply_blind(guard_id: StringName, seconds: float) -> void:
	var b: GuardBrain = get_guard(guard_id)
	if b != null and is_host():
		b.blind(seconds)

## Stagger: the guard is stunned `seconds` (brain stun; blind and cannot catch). Does nothing to a knocked-out guard.
func apply_stagger(guard_id: StringName, seconds: float) -> void:
	var b: GuardBrain = get_guard(guard_id)
	if b == null or not is_host() or b.knocked_out:
		return
	var st: Dictionary = statuses.get(guard_id, {})
	st["stagger"] = maxf(float(st.get("stagger", 0.0)), seconds)
	statuses[guard_id] = st
	b.stun(seconds)

## Tide: Soaked for `seconds` (refreshes). Combos read it through soaked_left(): Ember = Steam, Gale Gust = freeze.
func apply_soaked(guard_id: StringName, seconds: float) -> void:
	var b: GuardBrain = get_guard(guard_id)
	if b == null or not is_host() or b.knocked_out:
		return
	var st: Dictionary = statuses.get(guard_id, {})
	st["soaked"] = maxf(float(st.get("soaked", 0.0)), seconds)
	statuses[guard_id] = st

func soaked_left(guard_id: StringName) -> float:
	return float(statuses.get(guard_id, {}).get("soaked", 0.0))

func clear_soaked(guard_id: StringName) -> void:
	if statuses.has(guard_id):
		statuses[guard_id]["soaked"] = 0.0

## Host tick for statuses. Called from step().
func tick_statuses(delta: float) -> void:
	if statuses.is_empty():
		return
	for gid: Variant in statuses.keys():
		var st: Dictionary = statuses[gid]
		var b: GuardBrain = get_guard(gid)
		if b == null or b.knocked_out:
			statuses.erase(gid)
			continue
		if float(st.get("stagger", 0.0)) > 0.0:
			st["stagger"] = maxf(0.0, float(st["stagger"]) - delta)
		if float(st.get("soaked", 0.0)) > 0.0:
			st["soaked"] = maxf(0.0, float(st["soaked"]) - delta)
		var burn: float = float(st.get("burn_left", 0.0))
		if burn > 0.0:
			var dt: float = minf(delta, burn)
			st["burn_left"] = burn - dt
			st["burn_acc"] = float(st["burn_acc"]) + dt
			if float(st["burn_acc"]) >= BURN_TICK or burn - dt <= 0.0:
				var amount: float = BURN_DPS * float(st["burn_acc"])
				st["burn_acc"] = 0.0
				damage_guard(gid, amount, int(st["burn_from"]), st["burn_pos"], &"burn")
		if float(st.get("burn_left", 0.0)) <= 0.0 and float(st.get("stagger", 0.0)) <= 0.0 and float(st.get("soaked", 0.0)) <= 0.0:
			statuses.erase(gid)

func get_hp(guard_id: StringName) -> float:
	var b: GuardBrain = get_guard(guard_id)
	return b.hp if b != null else 0.0

## Host: a gunshot at `at` that guards within `radius` hear (small strength: fights have a clock, not an instant alarm).
func shot_noise(at: Vector3, radius: float = SHOT_NOISE_RADIUS, strength: float = SHOT_NOISE_STRENGTH) -> void:
	emit_noise(at, radius, strength)

const KO_SECONDS: float = 25.0
const SHOT_NOISE_RADIUS: float = 18.0
const SHOT_NOISE_STRENGTH: float = 0.12

func _ready() -> void:
	add_to_group(&"guard_manager") # CombatController finds the manager through this group

## Every peer: flash and, on a knockout, slump the body. The slump clears itself when the state leaves STUNNED.
func _apply_hit_fx(i: int, _hp_frac: float, down: bool, kind: StringName = &"hit") -> void:
	if i < 0 or i >= agents.size():
		return
	if agents[i].has_method(&"hit_react"):
		agents[i].call(&"hit_react", down, kind)

# --- main loop ---------------------------------------------------------------

## Set by Game while the crew lobby is open (ui/lobby.gd): guards stand still until the host presses Start.
static var hold: bool = false

func _physics_process(delta: float) -> void:
	if is_host() and not brains.is_empty() and not hold:
		step(delta)

## Host tick. Public so tests can drive it without a running scene.
func step(delta: float) -> void:
	tick_statuses(delta)
	var interval: float = 1.0 / sense_hz
	var fresh: bool = false
	for i: int in range(_lures.size() - 1, -1, -1):
		_lures[i]["left"] -= delta
		if _lures[i]["left"] <= 0.0:
			_lures.remove_at(i)
	for i: int in brains.size():
		var b: GuardBrain = brains[i]
		_next_sense[i] -= delta
		if _next_sense[i] <= 0.0:
			_next_sense[i] += interval
			if not fresh:
				fresh = true
				_targets = target_provider.call()
			if not _lures.is_empty():
				_sense_lures(b, i)
			b.sense(_targets, interval, alarm_level, los_func)
		b.move(delta, alarm_level, _nav_call)
		_tick_idle(i, b, delta)
	_snap_t -= delta
	if _snap_t <= 0.0:
		_snap_t = 1.0 / snapshot_hz
		_send_snapshot(delta)

func _process(delta: float) -> void:
	if agents.is_empty():
		return
	var host: bool = is_host()
	var k: float = minf(1.0, 12.0 * delta)
	for i: int in agents.size():
		var a: Node3D = agents[i]
		var b: GuardBrain = brains[i]
		if not host: # smooth toward the last snapshot
			b.pos = b.pos.lerp(_net_pos[i], k)
			b.yaw = lerp_angle(b.yaw, _net_yaw[i], k)
		a.position = b.pos
		a.rotation.y = b.yaw
		if a is GuardAgent:
			(a as GuardAgent).set_suspicion(b.suspicion)
			(a as GuardAgent).set_look_offset(b.look_yaw_offset if host else 0.0)
		a.tick(delta)

func _sense_lures(b: GuardBrain, i: int) -> void:
	if b.is_blind():
		return
	var eye: Vector3 = b.pos + Vector3(0.0, config.eye_height, 0.0)
	for lure: Dictionary in _lures:
		var seen: Dictionary = lure["seen"]
		if seen.has(i):
			continue
		var p: Vector3 = lure["pos"]
		if GuardPerception.sees_point(config, b.pos, b.yaw, p, alarm_level) \
				and (not los_func.is_valid() or los_func.call(eye, p + Vector3(0.0, 0.5, 0.0), null)):
			if b.notice_lure(p, lure["kind"], lure["linger"]):
				seen[i] = true

# --- defaults that read the real scene ---------------------------------------

## Reads Player nodes without depending on their script: position, velocity, scale, knocked_out.
## If a player has `get_guard_flags() -> int` (GuardTarget bits), that wins over the scale guess.
func _default_targets() -> Array:
	var out: Array = []
	var root: Node = get_node_or_null(players_root)
	if root == null:
		return out
	for p: Node in root.get_children():
		var body := p as Node3D
		if body == null:
			continue
		var t: GuardTarget = _target_pool.get(p.get_instance_id())
		if t == null:
			t = GuardTarget.new()
			t.id = int(p.get("peer_id")) if p.get("peer_id") != null else str(p.name).to_int()
			t.node = body
			_target_pool[p.get_instance_id()] = t
		t.pos = body.global_position
		var v: Variant = p.get("velocity")
		t.speed = Vector2(v.x, v.z).length() if v is Vector3 else 0.0
		if p.has_method(&"get_guard_flags"):
			t.flags = p.call(&"get_guard_flags")
		else:
			t.flags = 0
			if body.scale.y < 0.6:
				t.flags |= GuardTarget.SHRUNK
			elif body.scale.y > 1.5:
				t.flags |= GuardTarget.GROWN
			if p.get("knocked_out") == true:
				t.flags |= GuardTarget.DOWNED
		if p.get("crouching") == true: # Player.crouching (player.gd:92)
			t.flags |= GuardTarget.CROUCHED
		t.refresh()
		t.in_cover = p.get("in_cover") == true # Player.in_cover: crouched at cover; the brain treats chest and feet rays as blocked
		t.noise_mult *= BoothLoadout.noise_mult(get_tree(), t.id) # Phone Booth comfy_shoes
		if t.flags & GuardTarget.DISGUISED:
			t.vis_mult *= BoothLoadout.disguise_vis_mult(get_tree(), t.id) # emergency_wig
		out.append(t)
	if _target_pool.size() > out.size() + 8: # players left; drop stale entries
		_target_pool.clear()
	return out

## One raycast, only called for heroes already inside the cone and range.
func _default_los(eye: Vector3, point: Vector3, target: GuardTarget) -> bool:
	var viewport: Viewport = get_viewport()
	if viewport == null or viewport.world_3d == null:
		return true
	if _ray == null:
		_ray = PhysicsRayQueryParameters3D.new()
	_ray.from = eye
	_ray.to = point
	_ray.collision_mask = los_mask
	var hit: Dictionary = viewport.world_3d.direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return true
	var collider: Object = hit["collider"]
	if collider is CharacterBody3D or (target != null and collider == target.node):
		return true # heroes share layer 1 with walls; a body in the way is not cover
	return (hit["position"] as Vector3).distance_squared_to(point) < 0.36

# --- networking: host -> clients --------------------------------------------

## 6 bytes per guard: x and z in 2 cm steps (u16 each), yaw (u8), state (3 bits) + suspicion (5 bits).
func encode_snapshot() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(brains.size() * 6)
	for i: int in brains.size():
		var b: GuardBrain = brains[i]
		var o: int = i * 6
		data.encode_u16(o, clampi(roundi(b.pos.x * 50.0) + 32768, 0, 65535))
		data.encode_u16(o + 2, clampi(roundi(b.pos.z * 50.0) + 32768, 0, 65535))
		data[o + 4] = roundi(wrapf(b.yaw, 0.0, TAU) / TAU * 256.0) & 255
		data[o + 5] = (b.state << 5) | clampi(roundi(b.suspicion * 31.0), 0, 31)
	return data

func apply_snapshot(data: PackedByteArray) -> void:
	var n: int = mini(brains.size(), data.size() / 6)
	for i: int in n:
		var b: GuardBrain = brains[i]
		var o: int = i * 6
		_net_pos[i] = Vector3((data.decode_u16(o) - 32768) / 50.0, b.pos.y, (data.decode_u16(o + 2) - 32768) / 50.0)
		_net_yaw[i] = float(data[o + 4]) / 256.0 * TAU
		var new_state: int = data[o + 5] >> 5
		b.suspicion = float(data[o + 5] & 31) / 31.0
		if new_state != b.state:
			b.state = new_state
			_on_brain_state(new_state, i)
		elif i < agents.size():
			agents[i].set_guard_state(b.state, b.suspicion)
		if agents.is_empty(): # no bodies to interpolate: snap
			b.pos = _net_pos[i]
			b.yaw = _net_yaw[i]

func _send_snapshot(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or multiplayer.get_peers().is_empty():
		return
	var data: PackedByteArray = encode_snapshot()
	_force_snap_t -= maxf(delta, 1.0 / snapshot_hz)
	if data == _last_snap and _force_snap_t > 0.0:
		return # nothing moved; still resend once a second for late joiners
	_force_snap_t = 1.0
	_last_snap = data
	_rpc_snapshot.rpc(data)

@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(data: PackedByteArray) -> void:
	apply_snapshot(data)

@rpc("authority", "call_remote", "reliable")
func _rpc_hit(guard_index: int, hp_frac: float, down: bool, kind: StringName) -> void:
	_apply_hit_fx(guard_index, hp_frac, down, kind)

@rpc("authority", "call_remote", "reliable")
func _rpc_bark(i: int, bark_id: StringName, line_index: int) -> void:
	if i >= 0 and i < brains.size():
		_show_bark(i, bark_id, line_index)

## Guard key = last word of display name, lowercased ("Desk Darlene" -> &"darlene").
func guard_key(i: int) -> StringName:
	var parts: PackedStringArray = brains[i].display_name.strip_edges().to_lower().split(" ", false)
	return StringName(parts[parts.size() - 1]) if not parts.is_empty() else &""

## GuardBarks.personal_line arrives with the writing pass; until then this falls back to the generic line.
## has_method on the GDScript resource is true for static methods, and call() keeps this file parsing without it.
func _bark_line(i: int, bark_id: StringName, line_index: int) -> String:
	if bark_lines.has_method(&"personal_line"):
		return String(bark_lines.call(&"personal_line", guard_key(i), bark_id, line_index))
	return GuardBarks.line(bark_id, line_index)

func _tick_idle(i: int, b: GuardBrain, delta: float) -> void:
	_idle_t[i] -= delta
	_bark_hold[i] -= delta
	if _idle_t[i] > 0.0 or b.state != GuardBrain.State.PATROL or _bark_hold[i] > 0.0:
		return
	_idle_t[i] = IDLE_PERIOD
	if not bark_lines.has_method(&"personal_line"):
		return # no-op until PR 53 lands
	var line_index: int = randi() % 1000 # host decides; peers get the same index over the bark RPC
	if _bark_line(i, &"idle", line_index) == "":
		return
	_emit_bark(i, &"idle", line_index)

func _show_bark(i: int, bark_id: StringName, line_index: int) -> void:
	var line: String = _bark_line(i, bark_id, line_index)
	_bark_hold[i] = BARK_HOLD
	if i < agents.size():
		agents[i].show_bark(bark_id, line)
	bark.emit(brains[i].id, bark_id, line)

func _on_brain_bark(bark_id: StringName, i: int) -> void:
	_emit_bark(i, bark_id, randi() % maxi(1, GuardBarks.count(bark_id)))

## Host: show locally and replicate (bark id + line index) to clients, same path as every other bark.
func _emit_bark(i: int, bark_id: StringName, line_index: int) -> void:
	_show_bark(i, bark_id, line_index)
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server() and not multiplayer.get_peers().is_empty():
		_rpc_bark.rpc(i, bark_id, line_index)

func _on_brain_state(new_state: int, i: int) -> void:
	if i < agents.size():
		if new_state != GuardBrain.State.STUNNED and agents[i].has_method(&"clear_slump"):
			agents[i].call(&"clear_slump")
		agents[i].set_guard_state(new_state, brains[i].suspicion)
	guard_state_changed.emit(brains[i].id, new_state)

func _on_brain_spotted(peer_id: int, i: int) -> void:
	player_spotted.emit(brains[i].id, peer_id)

func _on_brain_caught(peer_id: int, i: int) -> void:
	player_caught.emit(brains[i].id, peer_id)
