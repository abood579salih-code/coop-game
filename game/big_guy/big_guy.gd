class_name BigGuy
extends CharacterBody3D
## The Big Guy: up to 4 heroes stacked in one stolen henchman suit. Host-authoritative.
## Roles (see BigGuyRoles): Legs walks the suit (sends input to the host at 30 Hz), Hat sees and pings, Arms interacts,
## Head answers questions. Occupants are hidden, collision-free, parked at the suit's sockets and cannot use powers
## (Player._physics_process hands them to occupant_tick). The suit is in groups `big_guy` and `disguised`; occupants
## have Player.disguised = true and are also in group `disguised` while inside.
## All discrete state changes go through reliable RPCs so every peer logs the same events; transform and suspicion
## replicate through the "Sync" MultiplayerSynchronizer.

signal occupants_changed

const GROUP_SUIT: StringName = &"big_guy"
const GROUP_DISGUISED: StringName = &"disguised"
const SPEED: float = 5.0
const ACCEL: float = 32.0
const GRAVITY: float = 26.0
const TURN_RATE: float = 8.0
const MOVING_SPEED: float = 0.6
const MAX_OCCUPANTS: int = 4
const SEND_INTERVAL: float = 1.0 / 30.0
const INPUT_TIMEOUT: float = 0.4
const PING_LIFETIME: float = 6.0
const ARMS_BUSY_TIME: float = 1.0
const ARMS_REACH: float = 4.5
const REARM_TIME: float = 8.0
const EJECT_KNOCK: float = 1.5
const CHAT_COMMIT: float = 1.2 ## idle time after the last quick_chat press before the highlighted line is said
const CAMERA_HEIGHT: float = 2.4
const MODEL_PATH: String = "res://assets/models/big_guy/big_guy.glb"
const MODEL_SCALE: float = 1.2 ## glb is a 2.6 m uniform; the collision capsule is 3.2 m
const LOOPED: Array[StringName] = [&"idle", &"walk", &"wobble"]
const SOCKET_Y: Dictionary = {&"legs": 0.6, &"arms": 1.3, &"head": 2.0, &"hat": 2.7}

var occupants: Array[int] = [] ## boarding order
var roles: Dictionary = {} ## peer id -> Array of role names
var suspicion: float = 0.0 ## 0..100, host-owned, replicated
signal wobble_changed(on: bool) ## every peer, when the replicated `wobbling` flips (AudioDirector plays The Wobble from it)
var wobbling: bool = false: ## replicated
	set(v):
		if v != wobbling:
			wobbling = v
			Log.event("big_guy_wobble", {"on": v})
			wobble_changed.emit(v)
			if v and is_inside_tree():
				Moments.on_wobble(_legs_peer())
var busted: bool = false
var ping_pos: Vector3 = Vector3.ZERO
var ping_left: float = 0.0
var chat_open: bool = false
var chat_question: String = ""
var chat_texts: PackedStringArray = []
var chat_sel: int = -1 ## local Head highlight (-1 = none yet)
var hint_text: String = ""
var hint_left: float = 0.0

var _local_player: Player
var _legs_move: Vector2 = Vector2.ZERO
var _legs_yaw: float = 0.0
var _legs_age: float = 99.0
var _send_accum: float = 0.0
var _chat_idle: float = 0.0
var _arms_busy_left: float = 0.0
var _rearm_left: float = 0.0
var _susp_log_accum: float = 0.0
var _chat_source: Node
var _saved: Dictionary = {} ## peer -> [collision_layer, collision_mask]
var _marker: MeshInstance3D
var _t: float = 0.0
var _suit_model: Node3D ## the GPT glb (null = gray-box fallback)
var _anim: AnimationPlayer
var _sockets: Dictionary = {} ## role -> Node3D (socket_legs/arms/head/hat in the glb)
var _prev_pos: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _one_shot_left: float = 0.0
var _hide_left: float = -1.0

@onready var _model: Node3D = $Model


static func find(node: Node) -> BigGuy:
	return node.get_tree().get_first_node_in_group(GROUP_SUIT) as BigGuy


func _ready() -> void:
	add_to_group(GROUP_SUIT)
	add_to_group(GROUP_DISGUISED)
	_prev_pos = global_position
	_load_model()
	var door: SuitDoor = SuitDoor.new()
	door.name = "Door"
	door.suit = self
	add_child(door)
	var ui: BigGuyUi = BigGuyUi.new()
	ui.name = "Ui"
	ui.suit = self
	add_child(ui)
	Net.player_left.connect(_on_player_left)
	Net.player_joined.connect(_on_player_joined)
	Game.alarm_level_changed.connect(func(level: int) -> void: Log.event("alarm_level", {"level": level}))
	var players: Node = get_node_or_null("../Players")
	if players != null:
		players.child_entered_tree.connect(func(_n: Node) -> void: _seat_all.call_deferred())


## Swaps the gray-box boxes for the animated glb. Missing or broken glb: keeps the boxes (and the shake in _update_model).
func _load_model() -> void:
	if not ResourceLoader.exists(MODEL_PATH):
		return
	var ps: PackedScene = load(MODEL_PATH) as PackedScene
	var inst: Node3D = ps.instantiate() as Node3D if ps != null else null
	if inst == null:
		return
	_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim == null:
		inst.free()
		return
	for role: StringName in SOCKET_Y:
		var sk: Node3D = inst.find_child("socket_%s" % role, true, false) as Node3D
		if sk != null:
			_sockets[role] = sk
	for n: String in ["Legs", "Torso", "Head", "Hat"]:
		var box: Node = _model.get_node_or_null(n)
		if box != null:
			box.queue_free()
	inst.name = "Suit"
	inst.scale = Vector3.ONE * MODEL_SCALE
	inst.rotation.y = 0.0
	_model.add_child(inst)
	_suit_model = inst
	for a: StringName in LOOPED:
		if _anim.has_animation(a):
			_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	PlayerReadability.apply(inst, Color(0.95, 0.8, 0.45), 0.6)
	CharacterQuality.apply(inst, &"boss")
	_anim.play(&"idle")


## World position where an occupant with `role` is parked: the glb socket, else the gray-box height.
func socket_position(role: StringName) -> Vector3:
	var sk: Node3D = _sockets.get(role) as Node3D
	if sk != null and sk.is_inside_tree():
		return sk.global_position
	return global_position + Vector3(0.0, float(SOCKET_Y[role]), 0.0)


func has_model() -> bool:
	return _suit_model != null


func current_animation() -> StringName:
	return _anim.current_animation if _anim != null else &""


## Peer id of whoever is the legs (0 when nobody).
func _legs_peer() -> int:
	for id: int in occupants:
		if has_role(id, &"legs"):
			return id
	return 0


func has_role(peer: int, role: StringName) -> bool:
	return (roles.get(peer, []) as Array).has(role)


func local_player() -> Player:
	return _local_player


func can_board() -> bool:
	return not busted and occupants.size() < MAX_OCCUPANTS


func _sender() -> int:
	var s: int = multiplayer.get_remote_sender_id()
	return 1 if s == 0 else s


func _player(id: int) -> Player:
	return get_node_or_null("../Players/%d" % id) as Player


# --- boarding (host) -----------------------------------------------------------------

func board(p: Player) -> void:
	if not multiplayer.is_server() or p == null or not can_board() or occupants.has(p.peer_id) or p.suit != null:
		return
	var ids: Array[int] = occupants.duplicate()
	ids.append(p.peer_id)
	_apply_occupants.rpc(PackedInt32Array(ids), false)


@rpc("any_peer", "call_local", "reliable")
func request_exit() -> void:
	if not multiplayer.is_server():
		return
	var s: int = _sender()
	if occupants.has(s):
		var ids: Array[int] = occupants.duplicate()
		ids.erase(s)
		_apply_occupants.rpc(PackedInt32Array(ids), false)


func _on_player_left(id: int) -> void:
	if multiplayer.is_server() and occupants.has(id):
		var ids: Array[int] = occupants.duplicate()
		ids.erase(id)
		_apply_occupants.rpc(PackedInt32Array(ids), false)


func _on_player_joined(id: int, _info: Dictionary) -> void:
	if multiplayer.is_server() and id != 1:
		_apply_occupants.rpc_id(id, PackedInt32Array(occupants), busted)


@rpc("authority", "call_local", "reliable")
func _apply_occupants(ids: PackedInt32Array, was_busted: bool) -> void:
	var old: Array[int] = occupants
	var fresh: Array[int] = []
	for id: int in ids:
		fresh.append(id)
	occupants = fresh
	roles = BigGuyRoles.assign(fresh)
	for i: int in old.size():
		if not fresh.has(old[i]):
			_release(old[i], i, was_busted)
	_seat_all()
	if was_busted and not busted:
		busted = true
		if _anim != null and _anim.has_animation(&"fall_apart"):
			_anim.play(&"fall_apart")
			_hide_left = _anim.get_animation(&"fall_apart").length
		else:
			_model.visible = false
		var bg_stats: RunStats = RunStats.of(get_tree())
		if bg_stats != null:
			for oid: int in old:
				bg_stats.add(oid, &"suit_collapses")
		Log.event("big_guy_busted", {"occupants": Array(old)})
	var role_log: Dictionary = {}
	for id: Variant in roles:
		role_log[str(id)] = (roles[id] as Array).map(func(r: StringName) -> String: return String(r))
	Log.event("suit_roles", {"occupants": Array(fresh), "roles": role_log})
	occupants_changed.emit()


func _seat_all() -> void:
	for id: int in occupants:
		var p: Player = _player(id)
		if p == null or p.suit == self:
			continue
		_saved[id] = [p.collision_layer, p.collision_mask]
		p.collision_layer = 0
		p.collision_mask = 0
		p.suit = self
		p.disguised = true
		p.add_to_group(GROUP_DISGUISED)
		p.launch_left = 0.0
		p.velocity = Vector3.ZERO
		_set_player_visible(p, false)
		if p.is_multiplayer_authority():
			_local_player = p
			var arm: SpringArm3D = p.get_node_or_null("CameraRig/Arm") as SpringArm3D
			if arm != null:
				arm.add_excluded_object(get_rid())
		Log.event("suit_boarded", {"id": id, "disguised": p.disguised})


func _release(id: int, index: int, tumble: bool) -> void:
	var p: Player = _player(id)
	if p == null:
		return
	if _saved.has(id):
		p.collision_layer = _saved[id][0]
		p.collision_mask = _saved[id][1]
		_saved.erase(id)
	p.suit = null
	p.disguised = false
	p.remove_from_group(GROUP_DISGUISED)
	_set_player_visible(p, true)
	if p.is_multiplayer_authority():
		var away: Vector3 = Vector3(sin(index * TAU / 4.0 + 0.7), 0.0, cos(index * TAU / 4.0 + 0.7))
		if tumble:
			p.global_position = global_position + away * 1.3 + Vector3.UP * 0.3
			p.announce_teleport()
			p.launch(away * 7.0, 0.35)
		else:
			p.global_position = global_position + global_transform.basis.z * 2.2 + global_transform.basis.x * (index - 1.5) * 0.9 + Vector3.UP * 0.2
			p.announce_teleport()
			p.velocity = Vector3.ZERO
		_local_player = null
		chat_sel = -1
		var arm: SpringArm3D = p.get_node_or_null("CameraRig/Arm") as SpringArm3D
		if arm != null:
			arm.remove_excluded_object(get_rid())
	Log.event("suit_left", {"id": id, "busted": tumble, "disguised": p.disguised})


func _set_player_visible(p: Player, on: bool) -> void:
	var body: Node3D = p.get_node_or_null("Body") as Node3D
	if body != null:
		body.visible = on
	for c: Node in p.get_children():
		if c is Label3D:
			(c as Label3D).visible = on


# --- per-tick (owner side, called by Player) ---------------------------------------------

## Runs on the occupant's owning peer instead of the normal Player movement/actions.
func occupant_tick(player: Player, delta: float) -> void:
	var inp: InputSource = player.input_source
	var my: Array = roles.get(player.peer_id, [])
	player._update_look()
	if inp.has_look_pitch():
		player.look_pitch = inp.get_look_pitch()
	player.velocity = Vector3.ZERO
	var socket: StringName = my[0] if not my.is_empty() else &"legs"
	player.global_position = socket_position(socket)
	var cam: PlayerCamera = player.get_node_or_null("CameraRig") as PlayerCamera
	if cam != null:
		cam.update_view(global_position + Vector3(0.0, CAMERA_HEIGHT, 0.0), player.look_yaw, player.look_pitch, delta)
	# Climb out: drop_power always; interact too when this player has no Arms (Arms needs interact).
	if inp.just_pressed(&"drop_power") or (not my.has(BigGuyRoles.ARMS) and inp.just_pressed(&"interact")):
		request_exit.rpc_id(1)
		return
	if my.has(BigGuyRoles.LEGS):
		_send_accum += delta
		if _send_accum >= SEND_INTERVAL:
			_send_accum = 0.0
			if multiplayer.is_server():
				_legs_input(inp.get_move(), player.look_yaw)
			else:
				_legs_input.rpc_id(1, inp.get_move(), player.look_yaw)
	if my.has(BigGuyRoles.HAT) and inp.just_pressed(&"ping"):
		_do_ping(player)
	if my.has(BigGuyRoles.ARMS) and inp.just_pressed(&"interact"):
		request_arms.rpc_id(1)
	if my.has(BigGuyRoles.HEAD):
		_head_tick(inp, delta)


func _head_tick(inp: InputSource, delta: float) -> void:
	if not chat_open:
		chat_sel = -1
		return
	if inp.just_pressed(&"quick_chat"):
		chat_sel = 0 if chat_sel < 0 else (chat_sel + 1) % maxi(chat_texts.size(), 1)
		_chat_idle = 0.0
	elif chat_sel >= 0:
		_chat_idle += delta
		if _chat_idle >= CHAT_COMMIT:
			request_chat.rpc_id(1, chat_sel)
			chat_sel = -1


func _do_ping(player: Player) -> void:
	var cam: Camera3D = player.get_node_or_null("CameraRig/Arm/Camera") as Camera3D
	if cam == null:
		return
	var from: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * 120.0, 1, [get_rid(), player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var point: Vector3
	if not hit.is_empty():
		point = hit["position"]
	elif dir.y < -0.05:
		point = from + dir * (-from.y / dir.y)
	else:
		return
	request_ping.rpc_id(1, point)


# --- Legs input and host simulation --------------------------------------------------------

@rpc("any_peer", "call_local", "unreliable")
func _legs_input(move: Vector2, yaw: float) -> void:
	if not multiplayer.is_server() or not has_role(_sender(), BigGuyRoles.LEGS):
		return
	_legs_move = move.limit_length(1.0)
	_legs_yaw = yaw
	_legs_age = 0.0


func _physics_process(delta: float) -> void:
	_t += delta
	ping_left = maxf(ping_left - delta, 0.0)
	if ping_left <= 0.0 and _marker != null:
		_marker.queue_free()
		_marker = null
	hint_left = maxf(hint_left - delta, 0.0)
	_update_model()
	if multiplayer.is_server():
		_host_tick(delta)


func _host_tick(delta: float) -> void:
	if busted:
		_rearm_left -= delta
		if _rearm_left <= 0.0:
			_apply_rearm.rpc()
		return
	_legs_age += delta
	_arms_busy_left = maxf(_arms_busy_left - delta, 0.0)
	var mv: Vector2 = _legs_move if (_legs_age < INPUT_TIMEOUT and not occupants.is_empty()) else Vector2.ZERO
	var wish: Vector3 = Basis(Vector3.UP, _legs_yaw) * Vector3(mv.x, 0.0, mv.y)
	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(wish * SPEED, ACCEL * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	if not wish.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-wish.x, -wish.z), 1.0 - exp(-TURN_RATE * delta))
	move_and_slide()
	_suspicion_tick(delta, wish)


func _suspicion_tick(delta: float, wish: Vector3) -> void:
	var moving: bool = Vector2(velocity.x, velocity.z).length() > MOVING_SPEED
	var disagree: bool = ping_left > 0.0 and BigGuyRules.disagrees(wish, ping_pos - global_position)
	var r: float = BigGuyRules.rate(moving, _arms_busy_left > 0.0, chat_open, disagree)
	if occupants.is_empty():
		r = BigGuyRules.RATE_CALM
	suspicion = clampf(suspicion + r * delta, 0.0, BigGuyRules.MAX_SUSPICION)
	if suspicion > BigGuyRules.WOBBLE_ON:
		wobbling = true
	elif suspicion < BigGuyRules.WOBBLE_OFF:
		wobbling = false
	_susp_log_accum += delta
	if _susp_log_accum >= 1.0:
		_susp_log_accum = 0.0
		Log.event("suspicion", {"value": snappedf(suspicion, 0.1)})
	if suspicion >= BigGuyRules.MAX_SUSPICION:
		_bust()


## Host: one-off change (handshake failed, a Head line). Negative = calming.
func add_suspicion(amount: float, reason: String) -> void:
	if not multiplayer.is_server() or busted:
		return
	suspicion = clampf(suspicion + amount, 0.0, BigGuyRules.MAX_SUSPICION)
	Log.event("suspicion_add", {"amount": amount, "reason": reason, "value": snappedf(suspicion, 0.1)})
	if suspicion > BigGuyRules.WOBBLE_ON:
		wobbling = true
	elif suspicion < BigGuyRules.WOBBLE_OFF:
		wobbling = false
	if suspicion >= BigGuyRules.MAX_SUSPICION:
		_bust()


func _bust() -> void:
	if busted:
		return
	for id: int in occupants:
		var p: Player = _player(id)
		if p != null:
			p.knock_out(EJECT_KNOCK)
	Game.set_alarm_level(Game.alarm_level + 1)
	Game.report_noise(global_position, 30.0)
	_rearm_left = REARM_TIME
	wobbling = false
	if _chat_source != null:
		host_close_chat()
	_apply_occupants.rpc(PackedInt32Array(), true)


@rpc("authority", "call_local", "reliable")
func _apply_rearm() -> void:
	busted = false
	_hide_left = -1.0
	_model.visible = true
	if multiplayer.is_server():
		suspicion = 0.0
	Log.event("big_guy_rearmed")


func _update_model() -> void:
	if _model == null:
		return
	if _suit_model != null:
		_update_animation()
		return
	if wobbling:
		var amp: float = 0.08 + 0.12 * clampf((suspicion - 50.0) / 50.0, 0.0, 1.0)
		_model.rotation.z = sin(_t * 9.0) * amp
		_model.rotation.x = cos(_t * 7.0) * amp * 0.5
	else:
		_model.rotation = _model.rotation.lerp(Vector3.ZERO, 0.2)


## Picks the clip from suit state: fall_apart on bust, handshake while Arms shake, wobble while `wobbling`, else
## walk/idle from the speed measured off the replicated position (velocity itself is host-only).
func _update_animation() -> void:
	var dt: float = get_physics_process_delta_time()
	_speed = lerpf(_speed, (global_position - _prev_pos).length() / maxf(dt, 0.0001), 0.3)
	_prev_pos = global_position
	_one_shot_left = maxf(_one_shot_left - dt, 0.0)
	if _hide_left >= 0.0:
		_hide_left -= dt
		if _hide_left < 0.0 and busted:
			_model.visible = false
		return
	if busted:
		return
	var want: StringName = &"idle"
	if _one_shot_left > 0.0:
		want = &"handshake"
	elif wobbling:
		want = &"wobble"
	elif _speed > MOVING_SPEED:
		want = &"walk"
	if want != _anim.current_animation or not _anim.is_playing():
		_anim.play(want, 0.15)


@rpc("authority", "call_local", "reliable")
func _apply_handshake() -> void:
	if _anim != null and _anim.has_animation(&"handshake"):
		_one_shot_left = _anim.get_animation(&"handshake").length
	Log.event("big_guy_handshake")


# --- Hat: pings -----------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_ping(point: Vector3) -> void:
	if not multiplayer.is_server() or not has_role(_sender(), BigGuyRoles.HAT):
		return
	if point.distance_to(global_position) > 130.0:
		return
	_apply_ping.rpc(point)


@rpc("authority", "call_local", "reliable")
func _apply_ping(point: Vector3) -> void:
	ping_pos = point
	ping_left = PING_LIFETIME
	if _marker != null:
		_marker.queue_free()
	_marker = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.35
	cm.height = 6.0
	_marker.mesh = cm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.72, 0.0, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.96, 0.72, 0.0)
	_marker.material_override = mat
	_marker.top_level = true
	add_child(_marker)
	_marker.global_position = point + Vector3.UP * 3.0
	Log.event("suit_ping", {"x": snappedf(point.x, 0.1), "z": snappedf(point.z, 0.1)})


# --- Arms ---------------------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_arms() -> void:
	if not multiplayer.is_server():
		return
	var s: int = _sender()
	if not has_role(s, BigGuyRoles.ARMS):
		return
	_arms_busy_left = ARMS_BUSY_TIME
	var player: Player = _player(s)
	var fwd: Vector3 = -global_transform.basis.z
	var best: Interactable = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var it: Interactable = n as Interactable
		if it == null or it.get_parent() == self:
			continue
		var to: Vector3 = it.global_position - global_position
		to.y = 0.0
		var d: float = to.length()
		if d > ARMS_REACH or (d > 1.2 and to.normalized().dot(fwd) < -0.5): ## reach: 4.5 m, front 240 degrees
			continue
		if d < best_d and it.can_interact(player):
			best_d = d
			best = it
	if best != null:
		Log.event("arms_interact", {"by": s, "target": String(best.name)})
		if best is Greeter:
			_apply_handshake.rpc()
		best.interact(player)
	else:
		Log.event("arms_flail", {"by": s})


## Host: show a prompt to everyone in the suit.
func say_hint(text: String, seconds: float) -> void:
	if multiplayer.is_server():
		_apply_hint.rpc(text, seconds)


@rpc("authority", "call_local", "reliable")
func _apply_hint(text: String, seconds: float) -> void:
	hint_text = text
	hint_left = seconds


# --- Head: quick chat -----------------------------------------------------------------------

func host_offer(source: Node, question: String, texts: PackedStringArray) -> void:
	if not multiplayer.is_server():
		return
	_chat_source = source
	_apply_chat.rpc(true, question, texts)


func host_close_chat() -> void:
	if not multiplayer.is_server():
		return
	_chat_source = null
	_apply_chat.rpc(false, "", PackedStringArray())


@rpc("authority", "call_local", "reliable")
func _apply_chat(open: bool, question: String, texts: PackedStringArray) -> void:
	chat_open = open
	chat_question = question
	chat_texts = texts
	chat_sel = -1
	_chat_idle = 0.0
	if open:
		Log.event("chat_offer", {"question": question, "count": texts.size()})
	else:
		Log.event("chat_closed")


@rpc("any_peer", "call_local", "reliable")
func request_chat(idx: int) -> void:
	if not multiplayer.is_server() or not chat_open or _chat_source == null:
		return
	if not has_role(_sender(), BigGuyRoles.HEAD) or idx < 0 or idx >= chat_texts.size():
		return
	_chat_source.call("answer", idx)


class SuitDoor extends Interactable:
	var suit: BigGuy

	func _init() -> void:
		interact_range = 3.0
		prompt = "Climb into the suit"

	func can_interact(player: Node3D) -> bool:
		var p: Player = player as Player
		return p != null and p.suit == null and suit != null and suit.can_board()

	func interact(player: Node3D) -> void:
		suit.board(player as Player)
