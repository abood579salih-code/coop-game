class_name GetawayCar
extends Gadget
## The planted getaway car (Level 01: an ice-cream truck in the dock alley). Up to 4 heroes hop in (interact). It leaves
## `depart_delay` seconds after the Centerpiece carrier boards, at once when every hero in the run is aboard, or when an
## occupant interacts again ("Floor it!"). It then drives `path` (world points; the first point is where it parks) in
## `drive_time` seconds on every peer; each occupant's own peer pins its player to its seat. At the end everyone hops out
## and the host emits rider_arrived for each. Usable when `need_phase` (GETAWAY) and `need_plant` allow it.
## Signals (host): departed(peers), rider_arrived(peer_id).

signal departed(peers: Array)
signal rider_arrived(peer_id: int)

enum State { PARKED, COUNTDOWN, DRIVING, GONE }

const SEATS: Array[Vector3] = [Vector3(-0.5, 1.2, 0.9), Vector3(0.5, 1.2, 0.9), Vector3(-0.5, 1.2, -0.6), Vector3(0.5, 1.2, -0.6)]
const EXHAUST_EVERY: float = 0.15

@export var path: PackedVector3Array = PackedVector3Array()
@export var drive_time: float = 4.0
@export var depart_delay: float = 3.0
@export var need_phase: bool = true
@export var need_plant: String = "car"
@export var always_visible: bool = false

var state: State = State.PARKED
var seats: Array[int] = [0, 0, 0, 0]

var _countdown: float = 0.0
var _drive_t: float = 0.0
var _body: Node3D
var _wheels: Array[Node3D] = []
var _jingle: AudioStreamPlayer3D
var _exhaust: float = 0.0
var _bob: float = 0.0
var _label: Label3D
var _seat_check: float = 0.0


func _ready() -> void:
	super()
	prompt = "Hop in the getaway truck"
	interact_range = 3.5
	if path.is_empty():
		path = PackedVector3Array([global_position, global_position + Vector3(0, 0, 30)])
	_build_visual()
	_place(0.0)
	Game.planted_escape_changed.connect(func(_id: String) -> void: _update_visible())
	Game.phase_changed.connect(func(_p: Game.Phase) -> void: _update_visible())
	_update_visible()


func _build_visual() -> void:
	_body = Node3D.new()
	_body.name = "Truck"
	_body.top_level = true
	add_child(_body)
	var white: StandardMaterial3D = GadgetFx.mat(Color("edf2f4"))
	var pink: StandardMaterial3D = GadgetFx.mat(Color("ff8fab"))
	GadgetFx.box(_body, Vector3(2.2, 1.6, 4.6), Vector3(0, 1.3, 0), white)
	GadgetFx.box(_body, Vector3(2.24, 0.35, 4.64), Vector3(0, 1.0, 0), pink)
	GadgetFx.box(_body, Vector3(2.0, 0.9, 1.3), Vector3(0, 1.0, -2.8), white) # cab
	GadgetFx.box(_body, Vector3(1.8, 0.5, 0.05), Vector3(0, 1.25, -3.46), GadgetFx.mat(Color(0.4, 0.7, 0.9, 0.7))) # windscreen
	GadgetFx.box(_body, Vector3(0.05, 0.8, 2.4), Vector3(1.13, 1.5, 0.3), GadgetFx.mat(Color("2b2d42"))) # serving hatch
	var cone: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.02
	cm.height = 1.0
	cone.mesh = cm
	cone.material_override = GadgetFx.mat(Color("e0a458"))
	cone.position = Vector3(0, 2.6, 0.4)
	_body.add_child(cone)
	var scoop: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	scoop.mesh = sm
	scoop.material_override = GadgetFx.mat(Color("ff8fab"), 0.3)
	scoop.position = Vector3(0, 3.25, 0.4)
	_body.add_child(scoop)
	var wm: CylinderMesh = CylinderMesh.new()
	wm.top_radius = 0.42
	wm.bottom_radius = 0.42
	wm.height = 0.3
	for z: float in [-2.6, 1.5]:
		for x: float in [-1.1, 1.1]:
			var w: MeshInstance3D = MeshInstance3D.new()
			w.mesh = wm
			w.material_override = GadgetFx.mat(Color("111111"))
			w.position = Vector3(x, 0.42, z)
			w.rotation.z = PI * 0.5
			_body.add_child(w)
			_wheels.append(w)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.pixel_size = 0.008
	_label.position = Vector3(0, 4.2, 0)
	_label.outline_size = 10
	_body.add_child(_label)


## Puts the truck at `t` seconds of its drive, facing along the path.
func _place(t: float) -> void:
	var total: float = RidePath.length(path)
	var d: float = RidePath.drive_progress(t, drive_time) * total
	var pos: Vector3 = RidePath.sample(path, d)
	var fwd: Vector3 = RidePath.heading(path, d)
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	_body.global_transform = Transform3D(Basis.looking_at(fwd.normalized(), Vector3.UP), pos)


func seat_position(i: int) -> Vector3:
	return _body.global_transform * SEATS[i]


func _usable() -> bool:
	if need_phase and Game.phase != Game.Phase.GETAWAY:
		return false
	return need_plant == "" or Game.planted_escape == need_plant


func _update_visible() -> void:
	var show: bool = always_visible or need_plant == "" or Game.planted_escape == need_plant
	_body.visible = show
	var jingle_on: bool = show and state != State.GONE and (_usable() or state == State.DRIVING)
	if jingle_on and _jingle == null:
		_jingle = GadgetFx.loop_on(_body, &"truck_jingle", -6.0)
	elif not jingle_on and _jingle != null:
		GadgetFx.stop_loop(_jingle)
		_jingle = null
	_refresh_label()


func _refresh_label() -> void:
	var n: int = seats.count(0)
	match state:
		State.PARKED:
			_label.text = "GETAWAY TRUCK\n%d seats free" % n if _usable() else "GETAWAY TRUCK"
		State.COUNTDOWN:
			_label.text = "LEAVING IN %d!" % ceili(_countdown)
		State.DRIVING:
			_label.text = ""
		State.GONE:
			_label.text = ""


func occupant_seat(peer: int) -> int:
	return seats.find(peer)


## Interactions are judged from the truck, not the node, so the hop-in range follows it.
func in_range(player: Node3D, slack: float = 0.0) -> bool:
	return player.global_position.distance_to(_body.global_position) <= interact_range + slack


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	if p == null or p.knocked_out or not _usable():
		return false
	if state != State.PARKED and state != State.COUNTDOWN:
		return false
	return occupant_seat(p.peer_id) != -1 or seats.has(0)


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	if occupant_seat(p.peer_id) != -1:
		Log.event("car_floor_it", {"by": p.peer_id})
		_depart()
		return
	var seat: int = seats.find(0)
	seats[seat] = p.peer_id
	Log.event("car_board", {"by": p.peer_id, "seat": seat, "carrying": String(p.carried_id)})
	_set_seats.rpc(seats, state == State.COUNTDOWN, _countdown, true)
	if _all_aboard():
		_depart()
	elif p.carried_id == VaultPrize.CARRY_ID and state == State.PARKED:
		state = State.COUNTDOWN
		_countdown = depart_delay
		_set_seats.rpc(seats, true, _countdown, false)


func _all_aboard() -> bool:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and occupant_seat(p.peer_id) == -1:
			return false
	return true


@rpc("authority", "call_local", "reliable")
func _set_seats(s: Array, counting: bool, countdown: float, boarded: bool) -> void:
	seats.assign(s)
	if state == State.PARKED or state == State.COUNTDOWN:
		state = State.COUNTDOWN if counting else State.PARKED
		_countdown = countdown
	if boarded:
		GadgetFx.play_at(self, &"truck_horn", _body.global_position, -8.0, 1.3)
		GadgetFx.pop(_body, 0.08, 0.3)
	_refresh_label()


func _depart() -> void:
	if state == State.DRIVING or state == State.GONE:
		return
	var riders: Array[int] = []
	for peer: int in seats:
		if peer != 0:
			riders.append(peer)
	Log.event("car_depart", {"riders": riders})
	_go.rpc(seats)
	departed.emit(riders)


@rpc("authority", "call_local", "reliable")
func _go(s: Array, start_t: float = 0.0) -> void:
	seats.assign(s)
	state = State.DRIVING
	_drive_t = start_t
	GadgetFx.play_at(self, &"truck_horn", _body.global_position)
	GadgetFx.play_at(self, &"engine_rev", _body.global_position, 2.0)
	GadgetFx.burst(self, _body.global_transform * Vector3(0, 0.4, 2.5), Color(0.5, 0.5, 0.5, 0.7), 20, 3.0, 0.35, 0.8, 50.0, 1.0)
	shake_near(_body.global_position, 0.35, 10.0)
	_update_visible()


func _physics_process(delta: float) -> void:
	if is_host() and (state == State.PARKED or state == State.COUNTDOWN):
		_seat_check += delta
		if _seat_check >= 0.2:
			_seat_check = 0.0
			_release_lost_seats()
	match state:
		State.COUNTDOWN:
			_countdown -= delta
			_refresh_label()
			if _countdown <= 0.0 and is_host():
				_depart()
		State.DRIVING:
			_drive_t += delta
			_place(_drive_t)
			_juice(delta)
			if _drive_t >= drive_time and is_host():
				_arrive()
	_pin_local()


## The local player's own peer keeps it in its seat (owner authority over movement).
func _pin_local() -> void:
	if state == State.GONE or seats == [0, 0, 0, 0]:
		return
	var me: Player = local_player()
	if me == null:
		return
	var seat: int = occupant_seat(me.peer_id)
	if seat == -1:
		return
	var jumped: bool = me.global_position.distance_to(seat_position(seat)) > 1.5 # boarding: a teleport onto the seat
	me.global_position = seat_position(seat)
	me.velocity = Vector3.ZERO
	if jumped:
		me.announce_teleport()


## Host: a hero who disconnected or got knocked out before the truck left loses the seat.
func _release_lost_seats() -> void:
	var changed: bool = false
	for i: int in seats.size():
		if seats[i] == 0:
			continue
		var p: Player = find_player(seats[i])
		if p == null or p.knocked_out:
			Log.event("car_unseat", {"by": seats[i]})
			seats[i] = 0
			changed = true
	if not changed:
		return
	var counting: bool = state == State.COUNTDOWN
	if counting: # keep counting only while the prize is still aboard
		counting = false
		for peer: int in seats:
			var p: Player = find_player(peer)
			if p != null and p.carried_id == VaultPrize.CARRY_ID:
				counting = true
	if not counting:
		state = State.PARKED
	_set_seats.rpc(seats, counting, _countdown, false)


func _juice(delta: float) -> void:
	if not GadgetFx.enabled():
		return
	_bob += delta
	for w: Node3D in _wheels:
		w.rotate_object_local(Vector3.UP, delta * 18.0)
	_body.position.y += sin(_bob * 22.0) * 0.03
	_exhaust += delta
	if _exhaust >= EXHAUST_EVERY:
		_exhaust = 0.0
		GadgetFx.burst(self, _body.global_transform * Vector3(0.6, 0.4, 2.4), Color(0.6, 0.6, 0.6, 0.5), 4, 1.5, 0.3, 0.7, 30.0, 1.5)


func _arrive() -> void:
	var riders: Array[int] = []
	for peer: int in seats:
		if peer != 0:
			riders.append(peer)
	Log.event("car_arrived", {"riders": riders})
	_finish.rpc()
	for peer: int in riders:
		rider_arrived.emit(peer)


@rpc("authority", "call_local", "reliable")
func _finish() -> void:
	_place(drive_time)
	var me: Player = local_player()
	if me != null:
		var seat: int = occupant_seat(me.peer_id)
		if seat != -1: # hop out to the side
			me.global_position = _body.global_transform * Vector3(2.0 + float(seat % 2), 0.3, SEATS[seat].z)
			me.velocity = Vector3.ZERO
			me.announce_teleport()
			me.launch(_body.global_basis.x * 3.0 + Vector3.UP * 3.0, 0.2)
	state = State.GONE
	seats.assign([0, 0, 0, 0])
	GadgetFx.play_at(self, &"truck_horn", _body.global_position, 0.0, 1.2)
	_update_visible()
	Log.event("car_finished")


func _sync_to(peer: int) -> void:
	if state == State.GONE:
		_finish.rpc_id(peer)
	elif state == State.DRIVING:
		_go.rpc_id(peer, seats, _drive_t)
	else:
		_set_seats.rpc_id(peer, seats, state == State.COUNTDOWN, _countdown, false)
