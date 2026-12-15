class_name Player
extends CharacterBody3D
## One hero. The owning peer simulates movement (owner authority); everything else is host-authoritative.
## Reads only its InputSource (PlayerInput for people, BotInput under --bot).

signal power_slots_changed
signal knocked_out_changed(is_down: bool)

const WALK_SPEED: float = 6.0
const SPRINT_SPEED: float = 9.0
const JUMP_VELOCITY: float = 9.0
const GRAVITY: float = 26.0
const FALL_GRAVITY_MULT: float = 1.4
const CUT_JUMP_MULT: float = 2.2 ## extra gravity when jump is released early
const GROUND_ACCEL: float = 70.0
const GROUND_DECEL: float = 80.0
const AIR_ACCEL: float = 35.0
const AIR_DECEL: float = 6.0 ## keep momentum in the air
const COYOTE_TIME: float = 0.12
const JUMP_BUFFER: float = 0.12
const TURN_RATE: float = 14.0
const KNOCKOUT_TIME: float = 10.0
const REVIVE_GRACE: float = 3.0
const SLOT_COUNT: int = 2
const POS_LOG_INTERVAL: float = 2.0
const CLIMB_SPEED: float = 4.0
const MAX_COLLIDER_HEIGHT: float = 3.8 ## a Grown player's collider stops growing here so a 4 m doorway fits

## Set by World's spawn function before the node enters the tree.
var peer_id: int = 1
var color_index: int = 0
var display_name: String = "Player"

var power_slots: Array[StringName] = [&"", &""]:
	set(v):
		power_slots = v
		power_slots_changed.emit()
var knocked_out: bool = false:
	set(v):
		knocked_out = v
		_update_down_visual()
		knocked_out_changed.emit(v)

## Powers state. body_scale and phasing replicate from the owner (MoveSync); carried_id from the host (PowerSync).
var body_scale: float = 1.0:
	set(v):
		if not is_equal_approx(v, body_scale):
			var old_scale: float = body_scale
			body_scale = v
			PowerFx.scale_changed(self, old_scale, v)
			_apply_body_scale()
			Log.event("body_scale", {"id": peer_id, "scale": snappedf(v, 0.01)})
var phasing: bool = false:
	set(v):
		if v != phasing:
			phasing = v
			PowerFx.phase_changed(self, v)
			if _body != null:
				_body.transparency = 0.6 if v else 0.0
			if crew != null:
				crew.set_phase(v)
			Log.event("phasing", {"id": peer_id, "on": v})
var carried_id: StringName = &"": ## what this player is holding (host-authoritative); Phase makes you drop it
	set(v):
		if v != carried_id:
			carried_id = v
			Log.event("carried", {"id": peer_id, "what": String(v)})
var speed_mult: float = 1.0 ## owner side
var rooted_left: float = 0.0 ## owner side: cannot move (Stretch tangle)
var launch_vel: Vector3 = Vector3.ZERO
var launch_left: float = 0.0
var ladder_contacts: int = 0
var laser_immune_until_msec: int = 0 ## host side: Pocket Rocket passengers pass laser grids
var powers: PowerController
var suit: BigGuy = null ## set by the Big Guy suit while this player is inside (cannot move or use powers)
var disguised: bool = false ## true inside the Big Guy suit: guards should ignore this player

var crew: CrewVisual = null ## rigged model under Body; null means the gray-box capsule fallback is showing
var input_source: InputSource
var look_yaw: float = 0.0
var look_pitch: float = -0.25

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _ko_left: float = 0.0
var _grace_left: float = 0.0
var _pos_log_accum: float = POS_LOG_INTERVAL ## first sample is logged on the first tick
var _camera: PlayerCamera

@onready var _body: MeshInstance3D = $Body
@onready var _power_sync: MultiplayerSynchronizer = $PowerSync
@onready var _camera_rig: PlayerCamera = $CameraRig
@onready var _shape_node: CollisionShape3D = $Shape
var _label: Label3D


func _enter_tree() -> void:
	peer_id = name.to_int()
	set_multiplayer_authority(peer_id)
	# Powers and knockout state belong to the host, not the owner.
	get_node("PowerSync").set_multiplayer_authority(1)


func _ready() -> void:
	_shape_node.shape = _shape_node.shape.duplicate() # the scene's shape resource is shared between instances
	powers = PowerController.new()
	powers.name = "Powers"
	add_child(powers)
	_body.material_override = Mats.player_mat(color_index)
	$Body/Nose.material_override = Mats.get_mat("white")
	_setup_crew()
	_make_name_label()
	add_to_group(&"players")
	power_slots_changed.connect(func() -> void: Log.event("power_slots", {"id": peer_id, "slots": power_slots.map(func(x: StringName) -> String: return String(x))}))
	knocked_out_changed.connect(func(down: bool) -> void: Log.event("ko_state", {"id": peer_id, "down": down}))
	if is_multiplayer_authority():
		input_source = BotInput.from_file(Cli.resolve_path(Cli.get_value("bot"))) if Cli.has("bot") else PlayerInput.new()
		add_child(input_source)
		_camera = _camera_rig
		_camera.setup(self)
		look_yaw = rotation.y
	else:
		_camera_rig.queue_free()
	_update_down_visual()
	_apply_body_scale()
	if Cli.has("give") and is_multiplayer_authority():
		_test_setup.rpc_id(1, Cli.get_value("give"), Cli.get_value("carry"))
	Log.event("player_spawned", {"id": peer_id, "owner": is_multiplayer_authority(), "color_index": color_index})


func _physics_process(delta: float) -> void:
	_log_position(delta)
	if multiplayer.is_server():
		_tick_host(delta)
	if not is_multiplayer_authority():
		return
	input_source.poll(delta)
	if suit != null:
		suit.occupant_tick(self, delta)
		return
	_update_look()
	_move(delta)
	_handle_actions()
	_camera.update_view(global_position, look_yaw, look_pitch, delta)


# --- movement --------------------------------------------------------------

func _update_look() -> void:
	var d: Vector2 = input_source.get_look_delta()
	look_yaw -= d.x
	look_pitch = clampf(look_pitch - d.y, -1.2, 0.6)
	if input_source.has_look_yaw():
		look_yaw = input_source.get_look_yaw()
	var face: int = input_source.get_face_peer()
	if face != 0:
		var target: Player = _find_player(face)
		if target != null:
			var to: Vector3 = target.global_position - global_position
			if Vector2(to.x, to.z).length() > 0.05:
				look_yaw = atan2(-to.x, -to.z)


## Swap the gray-box capsule for this player's crew model. Any failure keeps the capsule.
func _setup_crew() -> void:
	var c: CrewVisual = CrewVisual.new()
	if c.setup(self):
		crew = c
		_body.add_child(c)
		_body.mesh = null
		$Body/Nose.hide()
		c.set_phase(phasing)
	else:
		c.free()
		push_warning("crew model failed to load for color_index %d, using capsule" % color_index)


## Every peer: play the high-five pose (host calls this when a player presses high_five).
@rpc("any_peer", "call_local", "reliable")
func play_high_five_anim() -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender != 0 and sender != 1:
		return
	if crew != null:
		crew.play_high_five()


func _find_player(id: int) -> Player:
	if id > 0:
		return get_parent().get_node_or_null(str(id)) as Player
	var best: Player = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p == null or p == self:
			continue
		var dist: float = p.global_position.distance_squared_to(global_position)
		if dist < best_d:
			best_d = dist
			best = p
	return best


func _move(delta: float) -> void:
	if launch_left > 0.0:
		# Launched (Stretch pull, Pocket Rocket): fly straight, ignore gravity and input.
		launch_left -= delta
		velocity = launch_vel
		move_and_slide()
		if launch_left <= 0.0:
			velocity = launch_vel * 0.25
		return
	var on_floor: bool = is_on_floor()
	rooted_left = maxf(rooted_left - delta, 0.0)
	var move_in: Vector2 = Vector2.ZERO if knocked_out or rooted_left > 0.0 else input_source.get_move()
	var wish: Vector3 = Basis(Vector3.UP, look_yaw) * Vector3(move_in.x, 0.0, move_in.y)
	var speed: float = (SPRINT_SPEED if input_source.is_pressed(&"sprint") else WALK_SPEED) * speed_mult
	var target: Vector3 = wish * speed

	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var rate: float
	if wish.is_zero_approx():
		rate = GROUND_DECEL if on_floor else AIR_DECEL
	else:
		rate = GROUND_ACCEL if on_floor else AIR_ACCEL
	horiz = horiz.move_toward(target, rate * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z

	# Jump with coyote time, input buffering and variable height.
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)
	if not knocked_out and rooted_left <= 0.0 and input_source.just_pressed(&"jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote = 0.0
	var g: float = GRAVITY
	if velocity.y < 0.0:
		g *= FALL_GRAVITY_MULT
	elif velocity.y > 0.0 and not input_source.is_pressed(&"jump"):
		g *= CUT_JUMP_MULT
	if ladder_contacts > 0 and move_in.y < -0.1:
		velocity.y = CLIMB_SPEED # drawn ladders: push forward to climb
	elif not on_floor:
		velocity.y -= g * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if not wish.is_zero_approx() and not knocked_out:
		var want_yaw: float = atan2(-wish.x, -wish.z)
		rotation.y = lerp_angle(rotation.y, want_yaw, 1.0 - exp(-TURN_RATE * delta))
	move_and_slide()


# --- actions ---------------------------------------------------------------

func _handle_actions() -> void:
	if knocked_out:
		return
	if input_source.just_pressed(&"interact"):
		var target: Interactable = _find_interactable()
		if target != null:
			_request_interact.rpc_id(1, target.get_path())
	if input_source.just_pressed(&"power_1"):
		_on_power_pressed(0)
	if input_source.just_pressed(&"power_2"):
		_on_power_pressed(1)
	if input_source.just_pressed(&"drop_power"):
		_request_drop_power.rpc_id(1, powers.last_slot)
	if input_source.just_pressed(&"high_five"):
		_request_high_five.rpc_id(1)


func _find_interactable() -> Interactable:
	var best: Interactable = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var it: Interactable = n as Interactable
		if it == null or not it.in_range(self) or not it.can_interact(self):
			continue
		var d: float = it.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = it
	return best


@rpc("any_peer", "call_local", "reliable")
func _request_interact(target: NodePath) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != peer_id or knocked_out:
		return
	var it: Interactable = get_node_or_null(target) as Interactable
	if it == null:
		return
	var ok: bool = it.try_interact(self)
	Log.event("interact", {"by": peer_id, "target": String(it.name), "ok": ok})


## Owner pressed power key `slot`; the PowerController does the rest.
func _on_power_pressed(slot: int) -> void:
	Log.event("power_pressed", {"id": peer_id, "slot": slot, "power": String(power_slots[slot])})
	powers.press(slot)


## Owner side: start a straight-line flight (Stretch pull, Pocket Rocket).
func launch(vel: Vector3, time: float) -> void:
	launch_vel = vel
	launch_left = time


## Owner side. Scale replicates through MoveSync; collider, mesh, label and camera follow on every peer.
func set_body_scale(s: float) -> void:
	body_scale = s


@rpc("any_peer", "call_local", "reliable")
func _request_drop_power(slot: int) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != peer_id:
		return
	if slot < 0 or slot >= SLOT_COUNT or power_slots[slot] == &"":
		slot = SLOT_COUNT - 1 if power_slots[SLOT_COUNT - 1] != &"" else 0
	if power_slots[slot] != &"":
		Log.event("power_dropped", {"id": peer_id, "slot": slot, "power": String(power_slots[slot])})
		clear_power(slot)


@rpc("any_peer", "call_local", "reliable")
func _request_high_five() -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender == peer_id and not knocked_out:
		FusionSystem.of(self).high_five(self)


## Test helper (only honored on a host that is logging, i.e. under tools/run_tests.sh): `--give=shrink,phase --carry=crate`.
@rpc("any_peer", "call_local", "reliable")
func _test_setup(give: String, carry: String) -> void:
	if not multiplayer.is_server() or not Log.enabled:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != peer_id:
		return
	var ids: PackedStringArray = give.split(",", false)
	for i: int in mini(ids.size(), SLOT_COUNT):
		give_power(i, StringName(ids[i]))
	if not carry.is_empty():
		set_carried(StringName(carry))


# --- host-only state -------------------------------------------------------

func give_power(slot: int, id: StringName) -> void:
	if not multiplayer.is_server() or slot < 0 or slot >= SLOT_COUNT:
		push_warning("give_power is host-only and slot must be 0 or 1")
		return
	var s: Array[StringName] = power_slots.duplicate()
	s[slot] = id
	power_slots = s
	Log.event("power_given", {"id": peer_id, "slot": slot, "power": String(id)})


func clear_power(slot: int) -> void:
	give_power(slot, &"")


func set_carried(id: StringName) -> void:
	if not multiplayer.is_server():
		return
	carried_id = id


func knock_out(duration: float = KNOCKOUT_TIME) -> void:
	if not multiplayer.is_server() or knocked_out or _grace_left > 0.0:
		return
	_ko_left = duration
	knocked_out = true
	Log.event("knocked_out", {"id": peer_id})


func revive(by_peer: int = 0) -> void:
	if not multiplayer.is_server() or not knocked_out:
		return
	knocked_out = false
	_grace_left = REVIVE_GRACE
	Log.event("revived", {"id": peer_id, "by": by_peer})


func _tick_host(delta: float) -> void:
	_grace_left = maxf(_grace_left - delta, 0.0)
	if knocked_out:
		_ko_left -= delta
		if _ko_left <= 0.0:
			revive(0)


# --- cosmetics / logging ---------------------------------------------------

## What guards can tell about this hero (GuardTarget bits). Read by ai/guard_manager.gd through has_method().
func get_guard_flags() -> int:
	var f: int = 0
	if body_scale < 0.6:
		f |= GuardTarget.SHRUNK
	elif body_scale > 1.5:
		f |= GuardTarget.GROWN
	if phasing:
		f |= GuardTarget.PHASED
	if disguised:
		f |= GuardTarget.DISGUISED
	if knocked_out:
		f |= GuardTarget.DOWNED
	return f


func _update_down_visual() -> void:
	if _body == null:
		return
	_body.rotation.x = deg_to_rad(90.0) if knocked_out else 0.0
	_body.position.y = (0.4 if knocked_out else 0.9) * body_scale


func _apply_body_scale() -> void:
	if _body == null or _shape_node == null:
		return
	var s: float = body_scale
	var cap: CapsuleShape3D = _shape_node.shape as CapsuleShape3D
	cap.radius = 0.4 * s
	cap.height = minf(1.8 * s, MAX_COLLIDER_HEIGHT)
	_shape_node.position.y = cap.height * 0.5
	_body.scale = Vector3.ONE * s
	_update_down_visual()
	if _label != null:
		_label.position.y = 2.2 * s
	if _camera != null:
		_camera.zoom = clampf(s, 0.6, 2.5)


func _make_name_label() -> void:
	var label: Label3D = Label3D.new()
	_label = label
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.2, 0)
	label.pixel_size = 0.006
	label.modulate = Mats.player_mat(color_index).albedo_color.lightened(0.25)
	label.no_depth_test = true
	add_child(label)


func _log_position(delta: float) -> void:
	if not Log.enabled:
		return
	_pos_log_accum += delta
	if _pos_log_accum >= POS_LOG_INTERVAL:
		_pos_log_accum = 0.0
		Log.event("pos", {"id": peer_id, "x": snappedf(global_position.x, 0.01), "y": snappedf(global_position.y, 0.01), "z": snappedf(global_position.z, 0.01)})
