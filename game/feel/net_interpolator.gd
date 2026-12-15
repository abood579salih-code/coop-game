class_name NetInterpolator
extends Node
## Smooths a remote (non-owned) player. The CharacterBody stays exactly where MoveSync puts it (guards, doors and
## triggers keep using the authoritative position); only the VISUAL (Body mesh/model and the name label) is shown
## at an interpolated position ~100 ms in the past, so 20-30 Hz snapshots look like 100+ FPS motion.
## Snapshots are recorded whenever the replicated position changes. Between two snapshots we lerp; past the newest
## one we extrapolate with the last velocity for up to MAX_EXTRAPOLATE seconds (packet loss), then hold. A jump
## larger than TELEPORT_DIST (Swap, warp, respawn) clears the buffer and snaps.

const BUFFER_DELAY: float = 0.1
const MAX_EXTRAPOLATE: float = 0.25
const TELEPORT_DIST: float = 4.0
const MAX_SNAPSHOTS: int = 24

var player: Player
var offset: Vector3 = Vector3.ZERO ## world-space visual offset from the body, read by Player
var yaw_offset: float = 0.0

var _times: PackedFloat64Array = PackedFloat64Array()
var _pos: PackedVector3Array = PackedVector3Array()
var _yaw: PackedFloat32Array = PackedFloat32Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _log_accum: float = 0.0
var last_render_pos: Vector3 = Vector3.ZERO


func setup(p: Player) -> void:
	player = p
	process_physics_priority = 100 # after the synchronizer wrote this tick's state
	_record(true)


func _physics_process(_delta: float) -> void:
	_record(false)


func _process(delta: float) -> void:
	if player == null or _times.is_empty():
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	var s: Dictionary = NetSampler.sample(_times, _pos, _yaw, _vel, now - BUFFER_DELAY, MAX_EXTRAPOLATE)
	var vis: Vector3 = s["pos"]
	last_render_pos = vis
	offset = vis - player.global_position
	yaw_offset = angle_difference(player.rotation.y, float(s["yaw"]))
	player.apply_visual_offset(offset, yaw_offset)
	if Log.enabled:
		_log_accum += delta
		if _log_accum >= 0.1:
			_log_accum = 0.0
			Log.event("net_vis", {"id": player.peer_id, "x": snappedf(vis.x, 0.01), "y": snappedf(vis.y, 0.01), "z": snappedf(vis.z, 0.01), "t": snappedf(Time.get_unix_time_from_system(), 0.001)})


func _record(force: bool) -> void:
	var p: Vector3 = player.global_position
	var n: int = _times.size()
	if not force and n > 0 and _pos[n - 1].is_equal_approx(p) and _vel[n - 1].is_equal_approx(player.velocity) and is_equal_approx(_yaw[n - 1], player.rotation.y):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if n > 0 and _pos[n - 1].distance_to(p) > TELEPORT_DIST:
		_times.clear()
		_pos.clear()
		_yaw.clear()
		_vel.clear()
	_times.append(now)
	_pos.append(p)
	_yaw.append(player.rotation.y)
	_vel.append(player.velocity)
	if _times.size() > MAX_SNAPSHOTS:
		_times.remove_at(0)
		_pos.remove_at(0)
		_yaw.remove_at(0)
		_vel.remove_at(0)
