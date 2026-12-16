class_name TutorialComms
extends Node
## Owner-side input glue for Orientation Day, so the tutorial does not touch player.gd:
##  - Ping (middle mouse): ray from the camera; the host tags a guard near the ray (outlined through walls for
##    PING_GUARD_S for the whole team) or drops a marker at the hit point (PING_POINT_S).
##  - Quick-chat (T): each press says the next line of LINES to everyone. The intercom and BUDDY listen.
##    Placeholder until the core game has a quick-chat wheel; swap these calls for it when it lands.
##  - High-five (F) next to BUDDY: the host plays the simulated partner (Level00.buddy_five).
##  - Pocket Rocket fired from the rocket pad is aimed up at the buzzer (the core fusion fires flat).
##  - Carrying the Mug blocks sprint (it is full of cold coffee).

const LINES: Array[String] = ["Looks clear!", "Sorry!", "Need a hand!", "Over here!"]
const NEED_A_HAND: int = 2
const PING_RANGE: float = 60.0
const PING_POINT_S: float = 10.0
const PING_GUARD_S: float = 6.0
const PAD_RADIUS: float = 2.5

var level: Level00

var _next_line: int = 0
var _slowed: bool = false
var _saved_mult: float = 1.0
var _redirected_at: int = -100000


## ControlsLayer's PingChat (MMB ping, T quick chat) serves human players; the tutorial listens to it on the host.
## Bots (tests) have no mouse, so for them this node still pings and chats by itself.
const CORE_CHAT_TO_LINE: Array[int] = [3, 0, 1, 0, 2, 2] ## PingChat line -> LINES index (Over here, Go go go, Wait, Guard, High-five me, Help)

var _core: PingChat


func _ready() -> void:
	var layer: Node = get_tree().current_scene.get_node_or_null("Controls") if get_tree().current_scene != null else null
	_core = layer.get_node_or_null("PingChat") as PingChat if layer != null else null
	if _core != null and multiplayer.is_server():
		_core.ping_placed.connect(_on_core_ping)
		_core.chat_said.connect(_on_core_chat)


func _human(me: Player) -> bool:
	return _core != null and not (me.input_source is BotInput)


func _on_core_ping(peer: int, pos: Vector3, _kind: StringName) -> void:
	for p: Player in level.players():
		if p.peer_id == peer:
			level.on_ping(p, p.global_position + Vector3.UP * 1.6, pos)


func _on_core_chat(peer: int, idx: int) -> void:
	for p: Player in level.players():
		if p.peer_id == peer and idx >= 0 and idx < CORE_CHAT_TO_LINE.size():
			level.on_quick_chat(p, CORE_CHAT_TO_LINE[idx])


## The Player this peer controls, or null.
func local_player() -> Player:
	var me: int = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	for p: Player in level.players():
		if p.peer_id == me:
			return p
	return null


func _physics_process(_delta: float) -> void:
	var me: Player = local_player()
	if me == null or me.input_source == null:
		return
	var inp: InputSource = me.input_source
	if inp.just_pressed(&"ping") and not _human(me):
		_do_ping(me)
	if inp.just_pressed(&"quick_chat") and not _human(me):
		_req_chat.rpc_id(1, _next_line)
		_next_line = (_next_line + 1) % LINES.size()
	if inp.just_pressed(&"high_five") and level.buddy != null and level.flag("buddy_active") \
			and me.global_position.distance_to(level.buddy.global_position) <= Level00.BUDDY_REACH:
		_req_five.rpc_id(1)
	_rocket_redirect(me)
	_mug_sprint(me, inp)


func _do_ping(me: Player) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var from: Vector3 = cam.global_position if cam != null else me.global_position + Vector3.UP * 1.6
	var dir: Vector3 = -cam.global_transform.basis.z if cam != null else Vector3(-sin(me.look_yaw), 0, -cos(me.look_yaw))
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * PING_RANGE)
	q.exclude = [me.get_rid()]
	var hit: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
	var point: Vector3 = hit["position"] if not hit.is_empty() else from + dir * PING_RANGE
	_req_ping.rpc_id(1, from, point)


func _rocket_redirect(me: Player) -> void:
	if me.launch_left <= 0.0 or me.powers == null or me.powers.fusion_def == null or me.powers.fusion_def.id != &"pocket_rocket":
		_redirected_at = -100000 if me.launch_left <= 0.0 else _redirected_at
		return
	if _redirected_at > 0 or me.launch_vel.y > 4.0:
		return
	var pad: Node3D = level.marker("rocket_pad")
	if pad == null or Vector2(me.global_position.x - pad.global_position.x, me.global_position.z - pad.global_position.z).length() > PAD_RADIUS:
		return
	var target: Vector3 = level.marker("buzzer").global_position + Vector3(0, -0.6, 1.0)
	me.launch_vel = (target - me.global_position) / Level00.ROCKET_FLIGHT
	me.launch_left = Level00.ROCKET_FLIGHT
	_redirected_at = Time.get_ticks_msec()
	Log.event("rocket_redirected", {"id": me.peer_id})


func _mug_sprint(me: Player, inp: InputSource) -> void:
	var carrying: bool = me.carried_id == VaultPrize.CARRY_ID and is_equal_approx(me.body_scale, 1.0)
	if carrying and inp.is_pressed(&"sprint"):
		if not _slowed:
			_slowed = true
			_saved_mult = me.speed_mult
			me.speed_mult = _saved_mult * Player.WALK_SPEED / Player.SPRINT_SPEED
	elif _slowed:
		_slowed = false
		me.speed_mult = _saved_mult


func _sender() -> Player:
	var id: int = multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	for p: Player in level.players():
		if p.peer_id == id:
			return p
	return null


@rpc("any_peer", "call_local", "reliable")
func _req_ping(from: Vector3, point: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var p: Player = _sender()
	if p == null or from.distance_to(p.global_position) > 12.0:
		return
	var guard: StringName = level.on_ping(p, from, point)
	_show_ping.rpc(point, guard, p.color_index)


@rpc("authority", "call_local", "reliable")
func _show_ping(point: Vector3, guard: StringName, color_index: int) -> void:
	var m: Node3D = Node3D.new()
	m.name = "Ping"
	var l: Label3D = Label3D.new()
	l.text = "[ %s ]" % ("TREVOR" if guard == &"g1" else ("GUARD" if guard != &"" else "v"))
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0018
	l.font_size = 48
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Mats.PALETTE[Mats.PLAYER_COLORS[color_index % Mats.PLAYER_COLORS.size()]]
	l.position.y = 2.3 if guard != &"" else 0.4
	m.add_child(l)
	level.add_child(m)
	m.global_position = point
	if guard != &"":
		m.set_process(true)
		var follow: Callable = func() -> void:
			var b: GuardBrain = level.guards.manager.get_guard(guard) if level.guards != null else null
			if b != null and is_instance_valid(m):
				m.global_position = b.pos
		var t: Timer = Timer.new()
		t.wait_time = 0.05
		t.autostart = true
		t.timeout.connect(follow)
		m.add_child(t)
	get_tree().create_timer(PING_GUARD_S if guard != &"" else PING_POINT_S).timeout.connect(func() -> void:
		if is_instance_valid(m):
			m.queue_free())


@rpc("any_peer", "call_local", "reliable")
func _req_chat(line: int) -> void:
	if not multiplayer.is_server() or line < 0 or line >= LINES.size():
		return
	var p: Player = _sender()
	if p == null:
		return
	_show_chat.rpc(p.display_name, line)
	level.on_quick_chat(p, line)
	Log.event("quick_chat", {"by": p.peer_id, "line": line})


@rpc("authority", "call_local", "reliable")
func _show_chat(who: String, line: int) -> void:
	if level.director != null and level.director.hud != null:
		level.director.hud.aside(who, LINES[line])


@rpc("any_peer", "call_local", "reliable")
func _req_five() -> void:
	if not multiplayer.is_server():
		return
	var p: Player = _sender()
	if p != null:
		level.buddy_five(p)
