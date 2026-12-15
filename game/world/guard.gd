class_name Guard
extends CharacterBody3D
## Lair guard. All logic runs on the host; clients only follow the replicated transform, state and spot meter.
## Patrols a waypoint loop, sees heroes in a 70 degree / 12 m cone (raycast line of sight at 10 Hz), fills a spot meter,
## knocks the hero out when it is full, and walks to investigate noises (Game.noise_emitted).

enum State { PATROL, INVESTIGATE, ALERT }

const VIEW_RANGE: float = 12.0
const SHRUNK_VIEW_FACTOR: float = 0.3
const VIEW_HALF_ANGLE: float = 35.0 ## degrees, so the cone is 70 degrees wide
const VIEW_INTERVAL: float = 0.1 ## 10 Hz
const EYE_HEIGHT: float = 1.6
const PATROL_SPEED: float = 2.5
const INVESTIGATE_SPEED: float = 3.5
const ALERT_SPEED: float = 4.5
const SPOT_RATE: float = 0.7 ## meter per second while a hero is in view (x1.5 when closer than 5 m)
const SPOT_DECAY: float = 0.35
const ALARM_AT_SPOT: float = 0.5
const GRAVITY: float = 26.0

@export var waypoints: PackedVector3Array = PackedVector3Array()
## Where the guard runs when the vault is robbed (GETAWAY starts). Zero = ignore.
@export var alarm_target: Vector3 = Vector3.ZERO

## Replicated by the synchronizer (host authority).
var state: int = State.PATROL:
	set(v):
		if v != state:
			state = v
			_refresh_visual()
			Log.event("guard_state", {"name": String(name), "state": State.keys()[v]})
var spot: float = 0.0:
	set(v):
		spot = v
		_refresh_visual()

var _wp: int = 0
var _wait: float = 0.0
var _target: Vector3 = Vector3.ZERO
var _linger: float = 0.0
var _last_seen: Vector3 = Vector3.ZERO
var _scan_accum: float = 0.0
var _alarm_raised: bool = false
var _log_accum: float = 0.0
var _body: MeshInstance3D
var _mark: Label3D
var _mat: StandardMaterial3D


## Raises Game.alarm_level to at least `level` (host only, never lowers it).
static func raise_alarm(level: int) -> void:
	if Game.alarm_level < level:
		Game.set_alarm_level(level)
		Log.event("alarm_raised", {"level": level})


func _ready() -> void:
	add_to_group(&"guards")
	_body = $Body
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Mats.PALETTE["navy"]
	_body.material_override = _mat
	_mark = Label3D.new()
	_mark.position = Vector3(0, 2.3, 0)
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.pixel_size = 0.012
	add_child(_mark)
	var nose: MeshInstance3D = MeshInstance3D.new()
	var nm: BoxMesh = BoxMesh.new()
	nm.size = Vector3(0.2, 0.2, 0.5)
	nose.mesh = nm
	nose.position = Vector3(0, 1.5, -0.45)
	nose.material_override = Mats.get_mat("gold")
	add_child(nose)
	_make_sync()
	_refresh_visual()
	if waypoints.size() > 0:
		_target = waypoints[0]
	if _is_host():
		Game.noise_emitted.connect(_on_noise)
		Game.phase_changed.connect(_on_phase)


func _is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


func _make_sync() -> void:
	var sync: MultiplayerSynchronizer = MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg: SceneReplicationConfig = SceneReplicationConfig.new()
	for prop: String in [".:position", ".:rotation"]:
		cfg.add_property(NodePath(prop))
		cfg.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop: String in [".:state", ".:spot"]:
		cfg.add_property(NodePath(prop))
		cfg.property_set_replication_mode(NodePath(prop), SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	add_child(sync)


func _refresh_visual() -> void:
	if _mat == null or _mark == null:
		return
	var calm: Color = Mats.PALETTE["navy"]
	var hot: Color = Mats.PALETTE["red"]
	_mat.albedo_color = calm.lerp(hot, clampf(spot, 0.0, 1.0))
	_mark.text = ["", "?", "!"][clampi(state, 0, 2)]
	_mark.modulate = Color(1, 0.8, 0.1) if state == State.INVESTIGATE else Color(1, 0.2, 0.2)


func _physics_process(delta: float) -> void:
	if Log.enabled:
		_log_accum += delta
		if _log_accum >= 1.0:
			_log_accum = 0.0
			Log.event("guard_pos", {"name": String(name), "x": snappedf(global_position.x, 0.1), "z": snappedf(global_position.z, 0.1)})
	if not _is_host():
		return
	if Game.phase == Game.Phase.WON or Game.phase == Game.Phase.LOST:
		velocity = Vector3.ZERO
		return
	_scan_accum += delta
	if _scan_accum >= VIEW_INTERVAL:
		_scan_accum = 0.0
		_scan()
	_steer(delta)


# --- vision ---------------------------------------------------------------------

func _scan() -> void:
	var eye: Vector3 = global_position + Vector3.UP * EYE_HEIGHT
	var fwd: Vector3 = -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var best: Player = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null:
			continue
		add_collision_exception_with(p) # guards walk through heroes (no pushing, no getting stuck on a knocked-out one)
		# Heroes inside the Big Guy suit pass as henchmen; the suit's own suspicion handles getting caught.
		if p.knocked_out or p.disguised:
			continue
		var chest: Vector3 = p.global_position + Vector3.UP * p.body_scale
		var to: Vector3 = chest - eye
		if absf(to.y) > 6.0:
			continue
		var flat: Vector3 = Vector3(to.x, 0.0, to.z)
		var dist: float = flat.length()
		# Shrunk heroes are hard to spot: guards only notice them up close.
		var view_range: float = VIEW_RANGE * (SHRUNK_VIEW_FACTOR if p.body_scale < 0.5 else 1.0)
		if dist > view_range:
			continue
		if dist > 0.5 and fwd.angle_to(flat / dist) > deg_to_rad(VIEW_HALF_ANGLE):
			continue
		if not _line_of_sight(eye, chest, p):
			continue
		if dist < best_d:
			best_d = dist
			best = p
	if best != null:
		_last_seen = best.global_position
		var rate: float = SPOT_RATE * (1.5 if best_d < 5.0 else 1.0)
		spot = minf(spot + rate * VIEW_INTERVAL, 1.0)
		if state != State.ALERT:
			state = State.ALERT
			_linger = 2.0
		if spot >= ALARM_AT_SPOT and not _alarm_raised:
			_alarm_raised = true
			Log.event("guard_spotted", {"name": String(name), "id": best.peer_id})
			raise_alarm(1)
		if spot >= 1.0:
			_catch(best)
	else:
		spot = maxf(spot - SPOT_DECAY * VIEW_INTERVAL, 0.0)
		if spot == 0.0:
			_alarm_raised = false


func _line_of_sight(from: Vector3, to: Vector3, p: Player) -> bool:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 0xFFFFFFFF, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit["collider"] == p


func _catch(p: Player) -> void:
	Log.event("guard_caught", {"name": String(name), "id": p.peer_id})
	p.knock_out()
	raise_alarm(mini(maxi(Game.alarm_level + 1, 2), 3))
	spot = 0.0
	_alarm_raised = false
	state = State.PATROL
	_wait = 2.0


# --- movement -------------------------------------------------------------------

func _steer(delta: float) -> void:
	var goal: Vector3 = global_position
	var speed: float = 0.0
	match state:
		State.PATROL:
			if _wait > 0.0:
				_wait -= delta
			elif waypoints.size() >= 2:
				goal = waypoints[_wp]
				speed = PATROL_SPEED
				if _flat_dist(goal) < 0.5:
					_wp = (_wp + 1) % waypoints.size()
					_wait = 0.6
		State.INVESTIGATE:
			goal = _target
			speed = INVESTIGATE_SPEED
			if _flat_dist(goal) < 0.8:
				speed = 0.0
				_linger -= delta
				if _linger <= 0.0:
					_resume_patrol()
		State.ALERT:
			goal = _last_seen
			speed = ALERT_SPEED
			if _flat_dist(goal) < 0.8:
				speed = 0.0
				_linger -= delta
				if _linger <= 0.0 and spot <= 0.0:
					_resume_patrol()
	var dir: Vector3 = goal - global_position
	dir.y = 0.0
	if speed > 0.0 and dir.length() > 0.1:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-8.0 * delta))
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _resume_patrol() -> void:
	state = State.PATROL
	var best: float = INF
	for i: int in waypoints.size():
		var d: float = global_position.distance_squared_to(waypoints[i])
		if d < best:
			best = d
			_wp = i


# --- reactions ------------------------------------------------------------------

func _on_noise(pos: Vector3, radius: float) -> void:
	if state == State.ALERT or global_position.distance_to(pos) > radius + 2.0:
		return
	state = State.INVESTIGATE
	_target = pos
	_linger = 3.0
	Log.event("guard_investigate", {"name": String(name), "x": snappedf(pos.x, 0.1), "z": snappedf(pos.z, 0.1)})


func _on_phase(p: Game.Phase) -> void:
	if p == Game.Phase.GETAWAY and alarm_target != Vector3.ZERO and state != State.ALERT:
		state = State.INVESTIGATE
		_target = alarm_target
		_linger = 6.0
