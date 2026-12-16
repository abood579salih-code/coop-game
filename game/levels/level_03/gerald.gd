class_name Gerald
extends Node
## The sleeping kaiju as a game system: wraps GeraldModel (noise meter + lean state), runs it on the host, sends a
## 5-byte snapshot to clients at 10 Hz, and applies the lean on every peer:
##  - rotates the physics space's gravity vector (loose crates, the lifeboat, dropped things slide downhill);
##  - drifts the LOCAL hero downhill on slick floors in a shift lean, and everywhere in a wake roll (the player is
##    owner-authoritative, so each peer moves only its own hero, with move_and_collide so walls still stop you).
## Geometry never rotates (JSON tilt.implementation_note). Camera roll is left to the camera stream: read lean_deg.

signal tier_changed(tier: StringName)
signal woke ## host: noise hit 100

const SNAP_INTERVAL: float = 0.1
const DRIFT_SPEED: float = 1.0 ## m/s at a full shift lean on a slick floor (tilt tiers: "drifts you 1 m/s")
const ROLL_SPEED: float = 2.5 ## m/s at 18 degrees anywhere

var model: GeraldModel = GeraldModel.new()
## Rects (xz, Rect2) of slick rooms with their floor y: [{rect, y}].
var slick: Array[Dictionary] = []

var _snap_accum: float = 0.0
var _last_tier: StringName = &"calm"
var _last_gravity: Vector3 = Vector3.DOWN


func setup(data: Dictionary) -> void:
	var cell: float = float(data.get("units", {}).get("cell_m", 2.0))
	model.configure(data.get("noise", {}), data.get("tilt", {}), Vector3(21 * cell + cell * 0.5, 0.0, 9 * cell + cell * 0.5))


func _is_host() -> bool:
	return not Net.is_online or multiplayer.is_server()


## Host: Gerald hears something. `amount` is meter points (JSON noise.sources).
func add_noise(amount: float, at: Vector3, why: String = "") -> void:
	if not _is_host():
		return
	model.add_noise(amount, at)
	Log.event("gerald_noise", {"amount": amount, "why": why, "noise": snappedf(model.noise, 0.1)})


func _physics_process(delta: float) -> void:
	if _is_host():
		model.step(delta)
		if model.woke_this_step:
			Log.event("gerald_woke", {})
			woke.emit()
		_snap_accum += delta
		if _snap_accum >= SNAP_INTERVAL and Net.is_online:
			_snap_accum = 0.0
			_rpc_snapshot.rpc(model.encode())
	if model.tier != _last_tier:
		_last_tier = model.tier
		tier_changed.emit(model.tier)
	_apply_gravity()
	_drift_local(delta)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(bytes: PackedByteArray) -> void:
	model.decode(bytes)


func _apply_gravity() -> void:
	var g: Vector3 = model.gravity_vector()
	if g.distance_squared_to(_last_gravity) < 0.0001:
		return
	_last_gravity = g
	var vp: Viewport = get_viewport()
	if vp == null or vp.world_3d == null:
		return
	PhysicsServer3D.area_set_param(vp.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, g)


func _exit_tree() -> void:
	var vp: Viewport = get_viewport()
	if vp != null and vp.world_3d != null:
		PhysicsServer3D.area_set_param(vp.world_3d.space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, Vector3.DOWN)


func _drift_local(delta: float) -> void:
	if model.lean_deg < 8.0 or model.lean_dir == Vector2.ZERO:
		return
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or not p.is_multiplayer_authority() or not p.is_on_floor():
			continue
		var speed: float = 0.0
		if model.lean_deg >= 12.0:
			speed = ROLL_SPEED * model.lean_deg / 18.0
		elif is_slick(p.global_position):
			speed = DRIFT_SPEED
		if speed > 0.0:
			p.move_and_collide(Vector3(model.lean_dir.x, 0.0, model.lean_dir.y) * speed * delta)


func is_slick(pos: Vector3) -> bool:
	for s: Dictionary in slick:
		if absf(pos.y - float(s["y"])) < 2.0 and (s["rect"] as Rect2).has_point(Vector2(pos.x, pos.z)):
			return true
	return false
