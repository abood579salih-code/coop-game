class_name ZiplineRide
extends Gadget
## The planted zipline: a sagging cable from this node (the anchor, e.g. the Statue Terrace rail) to `end_point` (the
## hotel roof across the street). Interact at the anchor to clip on and slide down; several heroes can ride at once and
## the Centerpiece rides with its carrier. The rider's own peer moves its player along the cable (owner authority, like
## all movement), every peer draws a trolley with sparks over each rider, and the host judges arrival.
## Usable when `need_phase` (GETAWAY) and `need_plant` (Game.planted_escape, "" = no plant needed) allow it.
## Signal (host): rider_arrived(peer_id) -> the level decides WON if that player carries the prize.

signal rider_arrived(peer_id: int)

const HANG: float = 1.9 ## feet below the cable
const SPARK_EVERY: float = 0.12
const SEGMENTS: int = 14

@export var end_point: Vector3 = Vector3(0, 0, 20) ## world position of the far end of the cable (top of the far post)
@export var anchor_height: float = 2.6 ## cable height above this node
@export var sag: float = 1.6
@export var ride_time: float = 3.2
@export var need_phase: bool = true
@export var need_plant: String = "zipline"

var _riding: Dictionary = {} ## peer -> start msec (host, for validation)
var _local_t: float = -1.0 ## this peer's own ride clock, -1 = not riding
var _local_rider: Player
var _trolleys: Dictionary = {} ## peer -> {node: Node3D, spark: float, loop: AudioStreamPlayer3D}
var _cable_root: Node3D
var _cleanup: float = 0.0


func _ready() -> void:
	super()
	prompt = "Clip on the zipline"
	interact_range = 2.6
	_build_visual()
	Game.planted_escape_changed.connect(func(_id: String) -> void: _update_visible())
	_update_visible()


func cable_a() -> Vector3:
	return global_position + Vector3(0, anchor_height, 0)


func point_at(s: float) -> Vector3:
	return RidePath.cable_point(cable_a(), end_point, sag, s)


func _build_visual() -> void:
	_cable_root = Node3D.new()
	_cable_root.name = "Cable"
	add_child(_cable_root)
	var post_mat: StandardMaterial3D = GadgetFx.mat(Color("fb8500"))
	GadgetFx.box(_cable_root, Vector3(0.25, anchor_height + 0.2, 0.25), Vector3(0, (anchor_height + 0.2) * 0.5, 0), post_mat)
	var far: MeshInstance3D = GadgetFx.box(_cable_root, Vector3(0.3, 3.0, 0.3), Vector3.ZERO, post_mat)
	far.top_level = true
	far.global_position = end_point - Vector3(0, 1.3, 0)
	var cable_mat: StandardMaterial3D = GadgetFx.mat(Color("2b2d42"))
	var seg_mesh: CylinderMesh = CylinderMesh.new()
	seg_mesh.top_radius = 0.025
	seg_mesh.bottom_radius = 0.025
	seg_mesh.radial_segments = 6
	seg_mesh.height = 1.0
	for i: int in SEGMENTS:
		var a: Vector3 = point_at(float(i) / SEGMENTS)
		var b: Vector3 = point_at(float(i + 1) / SEGMENTS)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = seg_mesh
		mi.material_override = cable_mat
		mi.top_level = true
		_cable_root.add_child(mi)
		var dir: Vector3 = b - a
		var up: Vector3 = dir.normalized()
		var side: Vector3 = up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		mi.global_transform = Transform3D(Basis(side, up * dir.length(), side.cross(up)), (a + b) * 0.5)


func _update_visible() -> void:
	_cable_root.visible = need_plant == "" or Game.planted_escape == need_plant


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	if p == null or p.knocked_out or _riding.has(p.peer_id) or _local_rider == p:
		return false
	if need_phase and Game.phase != Game.Phase.GETAWAY:
		return false
	return need_plant == "" or Game.planted_escape == need_plant


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	_riding[p.peer_id] = Time.get_ticks_msec()
	Log.event("zip_start", {"by": p.peer_id, "carrying": String(p.carried_id)})
	_begin.rpc(p.peer_id)


@rpc("authority", "call_local", "reliable")
func _begin(peer: int) -> void:
	GadgetFx.play_at(self, &"zip_hook", cable_a())
	var tro: Node3D = Node3D.new()
	tro.top_level = true
	add_child(tro)
	GadgetFx.box(tro, Vector3(0.35, 0.2, 0.2), Vector3(0, 0.05, 0), GadgetFx.mat(Color("8d99ae")))
	GadgetFx.box(tro, Vector3(0.06, 1.3, 0.06), Vector3(0, -0.65, 0), GadgetFx.mat(Color("2b2d42")))
	GadgetFx.box(tro, Vector3(0.6, 0.06, 0.06), Vector3(0, -1.3, 0), GadgetFx.mat(Color("fb8500")))
	tro.global_position = cable_a()
	_trolleys[peer] = {"node": tro, "spark": 0.0, "loop": GadgetFx.loop_on(tro, &"zip_whirr")}
	var me: Player = local_player()
	if me != null and me.peer_id == peer:
		_local_rider = me
		_local_t = 0.0
		CameraShake.add(0.25)


func _physics_process(delta: float) -> void:
	if _local_rider != null and _local_t >= 0.0:
		if not is_instance_valid(_local_rider):
			_local_rider = null
		else:
			_local_t += delta
			var s: float = RidePath.zip_progress(_local_t, ride_time)
			_local_rider.global_position = point_at(s) - Vector3(0, HANG, 0)
			_local_rider.velocity = Vector3.ZERO
			if s >= 1.0:
				var dir: Vector3 = (end_point - cable_a())
				dir.y = 0.0
				_local_rider.launch(dir.normalized() * 4.0 + Vector3.UP * 3.0, 0.25)
				_local_t = -1.0
				var id: int = _local_rider.peer_id
				_local_rider = null
				Log.event("zip_landed_local", {"id": id})
				_report_arrival.rpc_id(1)
	_tick_trolleys(delta)
	if is_host() and not _riding.is_empty():
		_cleanup += delta
		if _cleanup >= 1.0:
			_cleanup = 0.0
			_expire_riders()


## Host: forget riders who left the game or never reported back, so their trolley goes and they can ride again.
func _expire_riders() -> void:
	var now: int = Time.get_ticks_msec()
	for peer: int in _riding.keys():
		if find_player(peer) == null or float(now - int(_riding[peer])) / 1000.0 > ride_time * 3.0:
			_riding.erase(peer)
			Log.event("zip_expired", {"id": peer})
			_landed.rpc(peer)


func _tick_trolleys(delta: float) -> void:
	if _trolleys.is_empty():
		return
	for peer: int in _trolleys.keys():
		var t: Dictionary = _trolleys[peer]
		var p: Player = find_player(peer)
		var tro: Node3D = t["node"]
		if p == null:
			_end_trolley(peer)
			continue
		tro.global_position = p.global_position + Vector3(0, HANG, 0)
		t["spark"] = float(t["spark"]) + delta
		if float(t["spark"]) >= SPARK_EVERY:
			t["spark"] = 0.0
			GadgetFx.burst(self, tro.global_position, Color("ffd166"), 6, 3.0, 0.04, 0.35, 60.0, -9.0, 3.0)


func _end_trolley(peer: int) -> void:
	var t: Dictionary = _trolleys.get(peer, {})
	_trolleys.erase(peer)
	if t.is_empty():
		return
	GadgetFx.stop_loop(t.get("loop"))
	(t["node"] as Node3D).queue_free()


@rpc("any_peer", "call_local", "reliable")
func _report_arrival() -> void:
	if not multiplayer.is_server():
		return
	var by: int = rpc_sender()
	if not _riding.has(by):
		return
	var elapsed: float = float(Time.get_ticks_msec() - int(_riding[by])) / 1000.0
	_riding.erase(by)
	var p: Player = find_player(by)
	var ok: bool = p != null and elapsed >= ride_time * 0.7 and p.global_position.distance_to(end_point) <= HANG + 4.0
	Log.event("ride_arrived", {"kind": "zipline", "id": by, "ok": ok, "carrying": String(p.carried_id) if p != null else ""})
	_landed.rpc(by)
	if ok:
		rider_arrived.emit(by)


@rpc("authority", "call_local", "reliable")
func _landed(peer: int) -> void:
	var p: Player = find_player(peer)
	var pos: Vector3 = p.global_position if p != null else end_point
	GadgetFx.play_at(self, &"zip_land", pos)
	GadgetFx.burst(self, pos, Color("c9c9c9"), 14, 3.0, 0.12, 0.6, 80.0, -6.0)
	_end_trolley(peer)
	shake_near(pos, 0.3, 6.0)
