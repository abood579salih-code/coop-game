class_name SecurityTerminal
extends Interactable
## Security-room terminal (docs/design/STEALTH_HEIST_V2.md, build order step 3; first slice of the inside-man role).
## Pressing E opens the CameraWall (owner-only minimap of guards seen by 4 camera spots) and freezes that player. While open, keys 1/2/3 spend a pip:
##   1 lock the nearest atrium/lobby shutter door to the highlighted spot for LOCK_TIME   2 loop cameras: guards within RADIUS of the spot blind BLIND_TIME
##   3 PA call: the nearest same-floor guard hears a noise at the spot and goes to look.
## Host holds `pips` (PIP_MAX, +1 per REGEN_S). Only the viewing peer is sent guard data, and only guards inside a camera radius (no wallhack).
## Extends Interactable (a Node3D), not StaticBody3D, because Player only finds Interactables; the desk collider is a child body.
## Must exist with the same name/path on every peer (Level01Stealth.install). Late joiners: pips and viewer are host-only state, nothing to sync.

const NODE_NAME: String = "SecurityTerminal"
const PIP_MAX: float = 3.0
const REGEN_S: float = 20.0
const SEALED_REGEN_S: float = 10.0
const RADIUS: float = 12.0
const BLIND_TIME: float = 6.0
const LOCK_TIME: float = 10.0
const DOOR_RANGE: float = 16.0
const FEED_PERIOD: float = 0.25
const NOISE_STRENGTH: float = 0.6
## Fixed camera spots: lobby, atrium, gallery, vault area (world metres, y = floor height; see Level01Stealth for the grid maths).
const CAM_SPOTS: Array[Vector3] = [Vector3(66, 0, 25), Vector3(40, 0, 20), Vector3(14, 0, 12), Vector3(66, 6, 14)]
const CAM_NAMES: Array[String] = ["Lobby", "Atrium", "Gallery", "Vault"]
const DOOR_IDS: Array[String] = ["d_atr_lob", "d_gal_atr"]

var pips: float = PIP_MAX ## host
var regen_s: float = REGEN_S ## host: seconds per pip; InsideManSeal drops it to SEALED_REGEN_S while the inside man is locked in
var viewer_peer: int = 0 ## host: peer using the terminal, 0 = free
var door_positions: Dictionary = {} ## door id -> world pos; filled by Level01Stealth.install (host uses it)

var _feed_t: float = 0.0
var _wall: CameraWall ## the viewing peer only


# --- pure logic (tests drive these) -----------------------------------------------------------------------------------

static func regen(p: float, delta: float, period: float = REGEN_S) -> float:
	return minf(PIP_MAX, p + delta / period)


static func can_spend(p: float) -> bool:
	return p >= 1.0


## Pips left after paying one, or -1.0 if there is not a whole pip.
static func spend(p: float) -> float:
	return p - 1.0 if can_spend(p) else -1.0


## Indices of guard positions within `radius` (3D) of at least one camera spot.
static func visible_guards(guard_positions: Array, cam_spots: Array, radius: float) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in guard_positions.size():
		for s: Variant in cam_spots:
			if (guard_positions[i] as Vector3).distance_to(s as Vector3) <= radius:
				out.append(i)
				break
	return out


## 0 calm (grey), 1 suspicious (amber), 2 hunting (red). GuardBrain.State: PATROL 0, INVESTIGATE 1, CHASE 2, SEARCH 3, RETURN 4, STUNNED 5.
static func state_class(brain_state: int) -> int:
	match brain_state:
		1, 3: return 1
		2: return 2
	return 0


## Index of the guard nearest `spot` on the same floor (|dy| <= max_dy), -1 if none.
static func nearest_guard(guard_positions: Array, spot: Vector3, max_dy: float) -> int:
	var best: int = -1
	var best_d: float = INF
	for i: int in guard_positions.size():
		var p: Vector3 = guard_positions[i]
		if absf(p.y - spot.y) > max_dy:
			continue
		var d: float = p.distance_to(spot)
		if d < best_d:
			best_d = d
			best = i
	return best


## Id of the door nearest `spot` in the ground plane within `max_d`, "" if none.
static func nearest_door(spot: Vector3, doors: Dictionary, max_d: float) -> String:
	var best: String = ""
	var best_d: float = max_d
	for id: Variant in doors:
		var p: Vector3 = doors[id]
		var d: float = Vector2(p.x - spot.x, p.z - spot.z).length()
		if d <= best_d:
			best_d = d
			best = String(id)
	return best


# --- node ------------------------------------------------------------------------------------------------------------

func _ready() -> void:
	super()
	prompt = "Use terminal"
	interact_range = 2.8
	var body: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.4, 1.0, 0.7)
	cs.shape = box
	cs.position.y = 0.5
	body.add_child(cs)
	add_child(body)
	var desk: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = box.size
	var dm: StandardMaterial3D = StandardMaterial3D.new()
	dm.albedo_color = Color(0.2, 0.22, 0.25)
	bm.material = dm
	desk.mesh = bm
	desk.position.y = 0.5
	add_child(desk)
	var screen: MeshInstance3D = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new()
	sm.size = Vector3(1.0, 0.6, 0.06)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.25, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.9, 0.5)
	mat.emission_energy_multiplier = 0.8
	sm.material = mat
	screen.mesh = sm
	screen.position = Vector3(0.0, 1.35, -0.2)
	add_child(screen)


func can_interact(_player: Node3D) -> bool:
	return viewer_peer == 0 or not is_inside_tree() or not multiplayer.is_server()


func interact(player: Node3D) -> void:
	var peer: int = int(player.get("peer_id"))
	if viewer_peer != 0 and viewer_peer != peer:
		StealthEvents.say(get_tree(), "Terminal in use.")
		return
	viewer_peer = peer
	_feed_t = 0.0
	_rpc_open.rpc_id(peer, pips)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	pips = regen(pips, delta, regen_s)
	if viewer_peer == 0:
		return
	if viewer_peer != 1 and not multiplayer.get_peers().has(viewer_peer):
		viewer_peer = 0
		return
	_feed_t -= delta
	if _feed_t <= 0.0:
		_feed_t = FEED_PERIOD
		_send_feed()


func _gm() -> GuardManager:
	return get_tree().get_first_node_in_group(&"guard_manager") as GuardManager


func _send_feed() -> void:
	var pos: PackedVector3Array = PackedVector3Array()
	var states: PackedByteArray = PackedByteArray()
	var gm: GuardManager = _gm()
	if gm != null:
		var all: Array = []
		var idx: Array[int] = []
		for i: int in gm.brains.size():
			if not gm.brains[i].knocked_out:
				all.append(gm.brains[i].pos)
				idx.append(i)
		for k: int in visible_guards(all, CAM_SPOTS, RADIUS):
			pos.append(all[k])
			states.append(state_class(gm.brains[idx[k]].state))
	_rpc_feed.rpc_id(viewer_peer, pips, pos, states)


# --- host: spending -----------------------------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func _req_spend(slot: int, cam: int) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != viewer_peer or cam < 0 or cam >= CAM_SPOTS.size() or slot < 1 or slot > 3:
		return
	if not can_spend(pips):
		StealthEvents.say(get_tree(), "No power left.")
		return
	var line: String = ""
	match slot:
		1: line = _do_lock(CAM_SPOTS[cam])
		2: line = _do_loop(CAM_SPOTS[cam])
		3: line = _do_pa(CAM_SPOTS[cam])
	if line.begins_with("!"): # refused, nothing spent
		StealthEvents.say(get_tree(), line.substr(1))
		return
	pips = spend(pips)
	StealthEvents.say(get_tree(), line)
	_feed_t = 0.0


@rpc("any_peer", "call_local", "reliable")
func _req_close() -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender == viewer_peer:
		viewer_peer = 0


func _do_lock(spot: Vector3) -> String:
	var id: String = nearest_door(spot, door_positions, DOOR_RANGE)
	if id == "":
		return "!No door near this camera."
	_rpc_lock.rpc(id, true)
	get_tree().create_timer(LOCK_TIME).timeout.connect(func() -> void:
		var g: Node = get_tree().root.get_node_or_null("Game") # autoload by name, so tests compile this script
		if g == null or int(g.get("alarm_level")) < 2: # lockdown keeps its own shutters down
			_rpc_lock.rpc(id, false))
	return "Door locked."


func _do_loop(spot: Vector3) -> String:
	var gm: GuardManager = _gm()
	if gm != null:
		for b: GuardBrain in gm.brains:
			if not b.knocked_out and b.pos.distance_to(spot) <= RADIUS:
				gm.apply_blind(b.id, BLIND_TIME)
	return "Cameras looped. Guards blind."


func _do_pa(spot: Vector3) -> String:
	var gm: GuardManager = _gm()
	if gm == null:
		return "!No guards on the grid."
	var live: Array = []
	for b: GuardBrain in gm.brains:
		live.append(b.pos if not b.knocked_out else Vector3(0.0, 9999.0, 0.0))
	var n: int = nearest_guard(live, spot, gm.config.max_height_diff)
	if n < 0:
		return "!No guard on this floor."
	var r: float = maxf(4.0, (live[n] as Vector3).distance_to(spot) + 0.5)
	gm.shot_noise(spot, r, NOISE_STRENGTH)
	return "PA call. A guard is checking."


# --- RPCs ---------------------------------------------------------------------------------------------------------

@rpc("authority", "call_local", "reliable")
func _rpc_lock(door_id: String, down: bool) -> void:
	var s: Node = get_parent().get_node_or_null("Shutter_%s" % door_id) if get_parent() != null else null
	if s != null and s.has_method("set_down"):
		s.call("set_down", down)


@rpc("authority", "call_local", "reliable")
func _rpc_open(p: float) -> void:
	if _wall != null and is_instance_valid(_wall):
		return
	_wall = CameraWall.new()
	_wall.set_pips(p)
	_wall.spend_pressed.connect(func(slot: int, cam: int) -> void: _req_spend.rpc_id(1, slot, cam))
	_wall.closed.connect(func() -> void: _req_close.rpc_id(1))
	get_tree().root.add_child(_wall)


@rpc("authority", "call_local", "unreliable")
func _rpc_feed(p: float, guard_pos: PackedVector3Array, states: PackedByteArray) -> void:
	if _wall != null and is_instance_valid(_wall):
		_wall.set_feed(p, guard_pos, states)
