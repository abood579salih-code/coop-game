class_name Player
extends CharacterBody3D
## One hero. The owning peer simulates movement (owner authority); everything else is host-authoritative.
## Reads only its InputSource (PlayerInput for people, BotInput under --bot).

signal power_slots_changed
signal knocked_out_changed(is_down: bool)
signal landed(fall_speed: float) ## owner side: touched the floor after being airborne
signal mantle_started(ledge_height: float)
signal slide_started
signal caged_changed(is_caged: bool)
## Local player only: sprint is held but not granted. `reason` is one of the SPRINT_BLOCK_* names; see sprint_block_text().
signal sprint_blocked(reason: StringName)

const SPRINT_BLOCK_CROUCH: StringName = &"crouching"
const SPRINT_BLOCK_CARRY: StringName = &"carrying"
const COVER_RANGE: float = 1.0
const LEAN_RATE: float = 9.0 ## peek smoothing, per second
const SPRINT_BLOCK_SUIT: StringName = &"big_guy_suit"
const SPRINT_BLOCK_TUTORIAL: StringName = &"tutorial_gate"
const SPRINT_BLOCK_FROZEN: StringName = &"frozen"
const SPRINT_BLOCK_REPEAT: float = 1.5 ## seconds between re-emits while the key stays held

const TUNING: MovementTuning = preload("res://feel/movement_tuning.tres")
const WALK_SPEED: float = 5.0 ## documentation mirrors of the tuning defaults (the Resource is the source of truth)
const SPRINT_SPEED: float = 8.0
const KNOCKOUT_TIME: float = 10.0
const REVIVE_GRACE: float = 3.0
const SLOT_COUNT: int = 2
const POS_LOG_INTERVAL: float = 2.0
const CLIMB_SPEED: float = 4.0
const MAX_COLLIDER_HEIGHT: float = 3.8 ## a Grown player's collider stops growing here so a 4 m doorway fits

## Set by World's spawn function before the node enters the tree.
var peer_id: int = 1
var color_index: int = 0
var element: StringName = &"ember" ## combat element: color_index mod 4 = ember, stone, tide, gale (set in _ready; F9 / --element= override)
var glide_left: float = 0.0 ## Gale Updraft: while > 0, falling with jump held uses 25% gravity
var combat: CombatController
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
			_apply_transparency()
			if crew != null:
				crew.set_phase(v)
			Log.event("phasing", {"id": peer_id, "on": v})
var carried_id: StringName = &"": ## what this player is holding (host-authoritative); Phase makes you drop it
	set(v):
		if v != carried_id:
			carried_id = v
			Log.event("carried", {"id": peer_id, "what": String(v)})
var sealed: bool = false ## Level 1 inside man: locked in the security office, element abilities off (host broadcast by InsideManSeal, not MoveSync)
var caged: bool = false: ## in the holding cell (host-authoritative, PowerSync): frozen until a teammate opens the bars
	set(v):
		if v != caged:
			caged = v
			caged_changed.emit(v)
			Log.event("caged_state", {"id": peer_id, "caged": v})
var carry_mode: int = DifficultyRules.Carry.NONE: ## how heavy the prize is for this hero (host-authoritative, PowerSync), see DifficultyRules
	set(v):
		if v != carry_mode:
			carry_mode = v
			Log.event("carry_mode", {"id": peer_id, "mode": v})
			if v == DifficultyRules.Carry.SOLO and is_multiplayer_authority():
				_toast_once("TOO HEAVY! Get a teammate to grab on (or get Grown)")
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

var tuning: MovementTuning = TUNING
var face_yaw_target: float = 0.0 ## yaw the body is turning toward (owner only; remote peers derive it from velocity)
var crouching: bool = false ## owner side, drives the collider height and the crouch pose; replicated (move_cfg) for the crouch clips
var lean: float = 0.0 ## -1 (left) .. 1 (right), owner side: peek out of cover while aiming (see _update_lean); replicated (move_cfg)
var _cover_hit: Dictionary = {} ## Cover.nearest() result while crouching, {} otherwise
var _peek_side: float = 0.0 ## +1 / -1 chosen when the peek starts, 0 while not peeking
var in_cover: bool = false ## crouching within 1 m of Cover; computed locally on every peer (crouching is replicated), not replicated itself
var sliding: bool = false
var mantling: bool = false
var crouch_amount: float = 0.0 ## 0 standing .. 1 fully crouched (smoothed), read by the camera and the pose
var feel: PlayerFeel = null
var net_interp: NetInterpolator = null
var visual_offset: Vector3 = Vector3.ZERO ## remote players: visual position relative to the body, local space
var visual_yaw: float = 0.0

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _slide_time: float = 0.0
var _crouch_prev: bool = false
var _slide_dir: Vector3 = Vector3.ZERO
var _ground_y: float = 0.0 ## feet height when last on the floor
var _was_on_floor: bool = true
var _fall_speed: float = 0.0
var _air_from_jump: bool = false ## airborne because of a jump (apex hang applies), not from walking off a ledge
var _mantle_t: float = 0.0
var _mantle_from: Vector3 = Vector3.ZERO
var _mantle_to: Vector3 = Vector3.ZERO
var _mantle_cd: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _true_log_accum: float = 0.0
var _ko_left: float = 0.0
var _grace_left: float = 0.0
var guard_blind_left: float = 0.0 ## host only: guards cannot see this hero (cape_clip escape)
var _pos_log_accum: float = POS_LOG_INTERVAL ## first sample is logged on the first tick
var _camera: PlayerCamera
var _hold_target: Interactable = null ## owner side: the hold-to-interact in progress
var _hold_have: float = 0.0
var _hold_need: float = 0.0
var _host_hold: Interactable = null ## host side: the hold the owner asked for
var _host_hold_t: float = 0.0
var _host_hold_done: bool = false
var _hud: PromptHud = null
static var _told_heavy: bool = false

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
	element = ElementDefs.element_for_color(color_index)
	combat = CombatController.new()
	combat.name = "Combat"
	add_child(combat)
	_body.material_override = Mats.player_mat(color_index)
	$Body/Nose.material_override = Mats.get_mat("white")
	_setup_crew()
	_make_name_label()
	collision_mask |= 16 # also collide with layer 5 "decor" (set-dressing boxes, art/dress/decor_collision.gd); guard sight rays use mask 1 and ignore it
	floor_snap_length = 0.35
	floor_constant_speed = true # same ground speed up and down ramps (no slow crawl uphill, no surge downhill)
	feel = PlayerFeel.new()
	feel.name = "Feel"
	add_child(feel)
	feel.setup(self)
	var grab: CarryGrabInteractable = CarryGrabInteractable.new()
	grab.name = "CarryGrab"
	add_child(grab)
	add_to_group(&"players")
	power_slots_changed.connect(func() -> void: Log.event("power_slots", {"id": peer_id, "slots": power_slots.map(func(x: StringName) -> String: return String(x))}))
	knocked_out_changed.connect(func(down: bool) -> void: Log.event("ko_state", {"id": peer_id, "down": down}))
	if is_multiplayer_authority():
		input_source = BotInput.from_file(Cli.resolve_path(Cli.get_value("bot"))) if Cli.has("bot") else GatedPlayerInput.new()
		add_child(input_source)
		_camera = _camera_rig
		_camera.setup(self)
		look_yaw = rotation.y
	else:
		_camera_rig.queue_free()
		# Remote players: the body sits where MoveSync puts it, the visual is interpolated (feel/net_interpolator.gd).
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		net_interp = NetInterpolator.new()
		net_interp.name = "NetInterp"
		add_child(net_interp)
		net_interp.setup(self)
	_last_pos = global_position
	_ground_y = global_position.y
	_update_down_visual()
	_apply_body_scale()
	if Cli.has("give") and is_multiplayer_authority():
		_test_setup.rpc_id(1, Cli.get_value("give"), Cli.get_value("carry"))
	if Cli.has("cage-at") and Log.enabled and is_multiplayer_authority(): # test helper: get "caught" N seconds after spawning
		get_tree().create_timer(float(Cli.get_value("cage-at"))).timeout.connect(func() -> void: _test_cage.rpc_id(1))
	Log.event("player_spawned", {"id": peer_id, "owner": is_multiplayer_authority(), "color_index": color_index})


func _physics_process(delta: float) -> void:
	_log_position(delta)
	if multiplayer.is_server():
		_tick_host(delta)
	_update_cover()
	if not is_multiplayer_authority():
		return
	input_source.poll(delta)
	if suit != null:
		suit.occupant_tick(self, delta)
		_check_sprint_blocked(delta, false)
		return
	if global_position.distance_to(_last_pos) > 4.0:
		reset_physics_interpolation() # teleport (Swap, warp, respawn): do not smear the render over the gap
	_update_look()
	_move(delta)
	_update_lean(delta)
	_handle_actions(delta)
	_camera.update_view(global_position, look_yaw, look_pitch, delta, lean, input_source.is_pressed(&"aim"))
	_last_pos = global_position


# --- lean and cover --------------------------------------------------------

## Owner side: peek. In cover (crouched within COVER_RANGE of Cover) holding aim pops out toward the open edge of the cover;
## otherwise lean eases back to 0. No peeking while sprinting, down, caged, sliding, mantling or carrying.
func _update_lean(delta: float) -> void:
	var want: float = 0.0
	var blocked: bool = knocked_out or caged or Game.lobby_hold or sliding or mantling \
			or input_source.is_pressed(&"sprint") and not crouching or _carry_slowed()
	if not blocked and crouching and input_source.is_pressed(&"aim") and not _cover_hit.is_empty():
		if _peek_side == 0.0:
			_peek_side = Cover.open_side(_cover_hit, look_yaw)
		want = _peek_side
	else:
		_peek_side = 0.0
	lean = lerpf(lean, want, 1.0 - exp(-LEAN_RATE * delta))
	if absf(lean - want) < 0.002:
		lean = want


## True while crouching within COVER_RANGE of a Cover node (guards use it to see you less). Peeking out removes it.
func _update_cover() -> void:
	_cover_hit = Cover.nearest(global_position, COVER_RANGE) if crouching else {}
	in_cover = not _cover_hit.is_empty() and absf(lean) < 0.35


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


## Camera proximity fade (PlayerCamera): 0 visible .. 1 hidden. Combined with Phase by max(), so neither undoes the other.
var view_fade: float = 0.0


func set_view_fade(f: float) -> void:
	if is_equal_approx(f, view_fade):
		return
	view_fade = f
	_apply_transparency()


func _apply_transparency() -> void:
	if _body != null:
		_body.transparency = maxf(0.6 if phasing else 0.0, view_fade)
	if crew != null:
		crew.view_fade = view_fade
		crew.set_phase(phasing)


## Swap the gray-box capsule for this player's crew model. Any failure keeps the capsule.
func _setup_crew() -> void:
	var c: CrewVisual = CrewVisual.new()
	_body.add_child(c) # setup needs the tree (BoneAttachments, rim overlay); removed again on failure
	if c.setup(self):
		crew = c
		_body.mesh = null
		$Body/Nose.hide()
		c.set_phase(phasing)
		if is_multiplayer_authority():
			PlayerReadability.add_fill_light(self, Mats.player_mat(color_index).albedo_color)
	else:
		_body.remove_child(c)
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


## Landing dip for the local camera (called by PlayerFeel).
func camera_land_dip(amount: float) -> void:
	if _camera != null:
		_camera.add_dip(amount)


func ground_y() -> float:
	return _ground_y


func _move(delta: float) -> void:
	var t: MovementTuning = tuning
	_mantle_cd = maxf(_mantle_cd - delta, 0.0)
	if mantling:
		_tick_mantle(delta)
		return
	if launch_left > 0.0:
		# Launched (Stretch pull, Pocket Rocket): fly straight, ignore gravity and input.
		launch_left -= delta
		sliding = false
		velocity = launch_vel
		move_and_slide()
		if launch_left <= 0.0:
			velocity = launch_vel * 0.25
		return
	var on_floor: bool = is_on_floor()
	if on_floor:
		_ground_y = global_position.y
	var sc: float = body_scale
	rooted_left = maxf(rooted_left - delta, 0.0)
	var frozen: bool = knocked_out or caged or rooted_left > 0.0 or Game.lobby_hold
	var move_in: Vector2 = Vector2.ZERO if frozen else input_source.get_move()
	var wish: Vector3 = Basis(Vector3.UP, look_yaw) * Vector3(move_in.x, 0.0, move_in.y)
	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)

	# Crouch and slide.
	var want_crouch: bool = not frozen and ladder_contacts == 0 and input_source.is_pressed(&"crouch")
	var crouch_edge: bool = want_crouch and not _crouch_prev
	_crouch_prev = want_crouch
	if want_crouch and not crouching:
		_set_crouch(true)
	elif not want_crouch and crouching:
		_set_crouch(false) # stays crouched while there is no headroom
	if crouch_edge and on_floor and not sliding and not _carry_slowed() and input_source.is_pressed(&"sprint") and horiz.length() >= t.slide_min_speed * speed_mult:
		_begin_slide(horiz)
	if sliding and (not want_crouch or not crouching):
		sliding = false
	crouch_amount = move_toward(crouch_amount, 1.0 if crouching else 0.0, delta * 9.0)

	var accel_k: float = MovementTuning.accel_scale_for(sc)
	var sprinting: bool = input_source.is_pressed(&"sprint") and not crouching
	_check_sprint_blocked(delta, frozen)
	var top_speed: float = t.sprint_speed if sprinting else t.walk_speed
	if carry_mode != DifficultyRules.Carry.NONE:
		top_speed = DifficultyRules.carry_top_speed(carry_mode, sprinting, t.walk_speed, t.sprint_speed)
	if crouching and on_floor:
		top_speed = t.crouch_speed
	var target: Vector3 = wish * top_speed * speed_mult * MovementTuning.speed_scale_for(sc)

	if sliding:
		horiz = _slide_velocity(horiz, wish, delta)
	else:
		var rate: float
		if wish.is_zero_approx():
			rate = t.ground_decel if on_floor else t.air_decel
		else:
			rate = t.ground_accel if on_floor else t.air_accel
			if on_floor and target.length() > t.walk_speed * speed_mult * 1.02 and horiz.length() > t.walk_speed * speed_mult * 0.95:
				rate = minf(rate, t.sprint_accel) # jog to sprint ramps over about 0.35 s instead of snapping
			if on_floor and not horiz.is_zero_approx():
				# Reversing or turning hard: brake harder so direction changes feel crisp.
				var align: float = horiz.normalized().dot(wish.normalized())
				rate *= 1.0 + (t.turn_accel_mult - 1.0) * clampf(0.5 - align * 0.5, 0.0, 1.0)
		horiz = horiz.move_toward(target, rate * accel_k * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z

	# Jump with coyote time, input buffering and variable height; mantle takes priority at a ledge.
	_coyote = t.coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	if not frozen and input_source.just_pressed(&"jump"):
		_jump_buffer = t.jump_buffer
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _try_start_mantle(wish, on_floor, frozen):
		return
	if MovementTuning.jump_fires(_jump_buffer, _coyote):
		velocity.y = t.jump_velocity * MovementTuning.jump_scale_for(sc)
		_jump_buffer = 0.0
		_coyote = 0.0
		if sliding:
			sliding = false
			_set_crouch(false)
		_air_from_jump = true
		Sfx.play_at(&"jump", global_position, 0.0, 1.0, self)
		if feel != null:
			feel.on_jump()
	if on_floor and velocity.y <= 0.0:
		_air_from_jump = false
	var g: float = MovementTuning.gravity_for(t, velocity.y, input_source.is_pressed(&"jump"), _air_from_jump)
	if glide_left > 0.0:
		glide_left = maxf(glide_left - delta, 0.0)
		if velocity.y < 0.0 and input_source.is_pressed(&"jump"):
			g *= 0.25
	if ladder_contacts > 0 and move_in.y < -0.1:
		velocity.y = CLIMB_SPEED # drawn ladders: push forward to climb
	elif not on_floor:
		velocity.y = maxf(velocity.y - g * delta, -t.terminal_velocity)
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if sliding and not on_floor and _coyote < t.coyote_time - 0.04:
		sliding = false
	var face: Vector3 = _slide_dir if sliding else wish
	if not face.is_zero_approx() and not knocked_out:
		var want_yaw: float = atan2(-face.x, -face.z)
		face_yaw_target = want_yaw # read by CrewVisual / PlayerFeel for the upper-body lead
		rotation.y = lerp_angle(rotation.y, want_yaw, 1.0 - exp(-t.turn_rate * delta))
	if on_floor and not sliding:
		_try_step_up(delta)
	var pre_vy: float = velocity.y
	move_and_slide()
	var now_floor: bool = is_on_floor()
	if not now_floor:
		_fall_speed = maxf(_fall_speed, -pre_vy)
	elif not _was_on_floor:
		if _fall_speed > 2.0:
			landed.emit(_fall_speed)
			# A heavy landing costs a little momentum (none below tuning.hard_land_speed).
			var keep: float = Gait.landing_speed_keep(_fall_speed, t)
			velocity.x *= keep
			velocity.z *= keep
		_fall_speed = 0.0
	else:
		_fall_speed = 0.0
	_was_on_floor = now_floor


var _sprint_prev: bool = false
var _sprint_block_cd: float = 0.0


## Why a held sprint is not granted right now, or &"" when it is. Priority: frozen, suit, crouch, tutorial gate, carry.
func sprint_block_reason(frozen: bool) -> StringName:
	if frozen:
		return SPRINT_BLOCK_FROZEN
	if suit != null:
		return SPRINT_BLOCK_SUIT
	if crouching:
		return SPRINT_BLOCK_CROUCH
	if carry_mode == DifficultyRules.Carry.NONE and carried_id != &"" and speed_mult < 1.0:
		return SPRINT_BLOCK_TUTORIAL # level 00 Mug: tutorial_comms.gd scales speed_mult down while sprint is held
	if (carry_mode == DifficultyRules.Carry.SOLO and not DifficultyRules.solo_can_sprint) \
			or (carry_mode == DifficultyRules.Carry.DUO and not DifficultyRules.duo_can_sprint):
		return SPRINT_BLOCK_CARRY
	return &""


## Emits sprint_blocked on the press edge and at most every SPRINT_BLOCK_REPEAT s while held. Owner only (this runs from _move).
func _check_sprint_blocked(delta: float, frozen: bool) -> void:
	var pressed: bool = input_source.is_pressed(&"sprint")
	_sprint_block_cd = maxf(_sprint_block_cd - delta, 0.0)
	if pressed and (not _sprint_prev or _sprint_block_cd <= 0.0):
		var reason: StringName = sprint_block_reason(frozen)
		if reason != &"":
			_sprint_block_cd = SPRINT_BLOCK_REPEAT
			sprint_blocked.emit(reason)
	_sprint_prev = pressed


## Short HUD text for a sprint_blocked reason.
static func sprint_block_text(reason: StringName) -> String:
	match reason:
		SPRINT_BLOCK_CROUCH:
			return "STAND UP TO SPRINT"
		SPRINT_BLOCK_CARRY:
			return "CARRYING: NO SPRINT"
		SPRINT_BLOCK_SUIT:
			return "BIG GUY SUIT: NO SPRINT"
		SPRINT_BLOCK_TUTORIAL:
			return "HEAVY! NO SPRINT WHILE CARRYING"
		SPRINT_BLOCK_FROZEN:
			return "CAN'T MOVE"
	return ""


func _set_crouch(on: bool) -> void:
	if on == crouching:
		return
	if not on:
		var stand_extra: float = minf(1.8 * body_scale, MAX_COLLIDER_HEIGHT) * (1.0 - tuning.crouch_height_mult)
		if test_move(global_transform, Vector3.UP * (stand_extra + 0.02)):
			return # no headroom: stay crouched
	crouching = on
	_apply_collider()


func _begin_slide(horiz: Vector3) -> void:
	sliding = true
	_slide_time = 0.0
	_slide_dir = horiz.normalized()
	velocity.x = horiz.x * tuning.slide_boost
	velocity.z = horiz.z * tuning.slide_boost
	slide_started.emit()
	Log.event("slide", {"id": peer_id, "speed": snappedf(horiz.length(), 0.1)})


## Slide physics: friction on flat ground, speed gained going downhill (momentum kept down ramps), slight steering.
func _slide_velocity(horiz: Vector3, wish: Vector3, delta: float) -> Vector3:
	var t: MovementTuning = tuning
	var speed: float = horiz.length()
	var downhill: Vector3 = Vector3.ZERO
	if is_on_floor():
		var n: Vector3 = get_floor_normal()
		downhill = Vector3(n.x, 0.0, n.z)
	var slope: float = downhill.length()
	var along: float = downhill.dot(_slide_dir)
	speed += t.slide_downhill_gain * along * delta
	speed -= t.slide_friction * (1.0 if slope < 0.08 else 0.3) * delta
	if slope < 0.08:
		_slide_time += delta
	if not wish.is_zero_approx():
		_slide_dir = _slide_dir.slerp(wish.normalized(), clampf(1.6 * delta, 0.0, 1.0)).normalized()
	if speed < t.slide_end_speed or _slide_time > t.slide_max_time:
		sliding = false
		return _slide_dir * maxf(speed, 0.0)
	return _slide_dir * speed


## Walk over small steps (<= tuning.step_height * body_scale) without jumping. Only on flat ground.
func _try_step_up(delta: float) -> void:
	var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if h.length() < 0.8 or get_floor_normal().y < 0.98:
		return
	var max_h: float = tuning.step_height * body_scale
	var probe: Vector3 = h.normalized() * maxf(h.length() * delta, 0.12 * body_scale)
	var xf: Transform3D = global_transform
	if not test_move(xf, probe):
		return
	var up: Vector3 = Vector3.UP * max_h
	if test_move(xf, up):
		return
	var raised: Transform3D = xf.translated(up)
	if test_move(raised, probe):
		return # wall is taller than a step
	var down: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(raised.translated(probe), Vector3.DOWN * (max_h + 0.05), down):
		return
	if down.get_normal().y < 0.7:
		return
	var rise: float = max_h - down.get_travel().length()
	if rise > 0.02:
		global_position.y += rise + 0.01
		if feel != null:
			feel.on_step_up(rise + 0.01) # the model eases up the step instead of popping


# --- mantle ------------------------------------------------------------------

func _try_start_mantle(wish: Vector3, on_floor: bool, frozen: bool) -> bool:
	if frozen or _mantle_cd > 0.0 or phasing or ladder_contacts > 0 or wish.length() < 0.3 or sliding:
		return false
	if on_floor and _jump_buffer <= 0.0:
		return false
	var hit: Dictionary = LedgeProbe.find(self, wish.normalized(), tuning)
	if hit.is_empty():
		return false
	mantling = true
	_mantle_t = 0.0
	_mantle_from = global_position
	_mantle_to = hit["dest"]
	_jump_buffer = 0.0
	velocity = Vector3.ZERO
	if crouching:
		_set_crouch(false)
	mantle_started.emit(float(hit["height"]))
	Log.event("mantle", {"id": peer_id, "height": snappedf(float(hit["height"]), 0.01), "scale": snappedf(body_scale, 0.01)})
	return true


func _tick_mantle(delta: float) -> void:
	if knocked_out or launch_left > 0.0:
		mantling = false
		return
	_mantle_t += delta / (tuning.mantle_time * pow(maxf(body_scale, 0.3), 0.5))
	var k: float = clampf(_mantle_t, 0.0, 1.0)
	var up_k: float = clampf(k / 0.6, 0.0, 1.0)
	up_k = 1.0 - (1.0 - up_k) * (1.0 - up_k)
	var fw_k: float = smoothstep(0.0, 1.0, clampf((k - 0.45) / 0.55, 0.0, 1.0))
	var before: Vector3 = global_position
	var pos: Vector3 = Vector3(lerpf(_mantle_from.x, _mantle_to.x, fw_k), lerpf(_mantle_from.y, _mantle_to.y, up_k), lerpf(_mantle_from.z, _mantle_to.z, fw_k))
	global_position = pos
	velocity = (pos - before) / maxf(delta, 0.0001)
	if k >= 1.0:
		mantling = false
		_mantle_cd = tuning.mantle_cooldown
		velocity = Vector3.ZERO
		_ground_y = global_position.y
		_was_on_floor = true
		_fall_speed = 0.0
		if feel != null:
			feel.on_mantle_end()


# --- actions ---------------------------------------------------------------

func _handle_actions(delta: float) -> void:
	if knocked_out or caged:
		_end_hold()
		return
	if _hold_target != null:
		_update_hold(delta)
	elif input_source.just_pressed(&"interact"):
		var target: Interactable = _find_interactable()
		if target != null:
			var need: float = _hold_need_for(target)
			if need > 0.0:
				_begin_hold(target, need)
			else:
				_request_interact.rpc_id(1, target.get_path())
	if input_source.just_pressed(&"power_1"):
		_on_power_pressed(0)
	if input_source.just_pressed(&"power_2"):
		_on_power_pressed(1)
	if input_source.just_pressed(&"drop_power"):
		_request_drop_power.rpc_id(1, powers.last_slot)
	if input_source.just_pressed(&"high_five"):
		_request_high_five.rpc_id(1)


## True while a carried heavy prize caps this hero's speed (no sliding then).
func _carry_slowed() -> bool:
	return carry_mode == DifficultyRules.Carry.SOLO or carry_mode == DifficultyRules.Carry.DUO


# --- hold to interact (revive, cell bars, window smash) ----------------------------------

## Seconds this hero must hold interact on `it`: the target's own time, shortened by the lucky_sock perk (Phone Booth).
func _hold_need_for(it: Interactable) -> float:
	var need: float = it.get_hold_time(self)
	return need / BoothLoadout.interact_mult(get_tree(), peer_id) if need > 0.0 else need


func _begin_hold(target: Interactable, need: float) -> void:
	_hold_target = target
	_hold_have = 0.0
	_hold_need = need
	_request_hold.rpc_id(1, target.get_path(), true)
	_show_hold(0.0)


## Owner side, every tick while holding: the same checks the host makes, so the bar vanishes when the hold would fail.
func _update_hold(delta: float) -> void:
	var t: Interactable = _hold_target
	if not is_instance_valid(t) or not input_source.is_pressed(&"interact") or not t.can_interact(self) \
			or not t.in_range(self, Interactable.RANGE_SLACK):
		_end_hold()
		return
	_hold_have += delta
	_show_hold(minf(_hold_have / maxf(_hold_need, 0.01), 1.0))


func _end_hold() -> void:
	if _hold_target == null:
		return
	_hold_target = null
	_request_hold.rpc_id(1, NodePath(), false)
	_show_hold(-1.0)


func _prompt_hud() -> PromptHud:
	if _hud == null or not is_instance_valid(_hud):
		var layer: Node = get_tree().current_scene.get_node_or_null("Controls") if get_tree().current_scene != null else null
		_hud = (layer as ControlsLayer).prompts if layer is ControlsLayer else null
	return _hud


func _show_hold(frac: float) -> void:
	var hud: PromptHud = _prompt_hud()
	if hud != null:
		hud.set_hold_progress(frac, _hold_target.prompt if _hold_target != null and is_instance_valid(_hold_target) else "")


func _toast_once(text: String) -> void:
	if _told_heavy:
		return
	_told_heavy = true
	var hud: PromptHud = _prompt_hud()
	if hud != null:
		hud.toast(text)


## Owner asks the host to start (on) or stop (off) timing a hold. The host completes it; nothing the owner sends can skip the time.
@rpc("any_peer", "call_local", "reliable")
func _request_hold(target: NodePath, on: bool) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != peer_id:
		return
	_host_hold = null
	_host_hold_t = 0.0
	_host_hold_done = false
	if not on or knocked_out or caged:
		return
	var it: Interactable = get_node_or_null(target) as Interactable
	if it == null:
		return
	if it.get_hold_time(self) <= 0.0:
		_do_interact(it)
	elif it.can_interact(self) and it.in_range(self, Interactable.RANGE_SLACK):
		_host_hold = it
		Log.event("hold_start", {"by": peer_id, "target": String(it.name), "need": _hold_need_for(it)})
	else:
		_refuse(it)


func _find_interactable() -> Interactable:
	var best: Interactable = null
	var best_d: float = INF
	for n: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var it: Interactable = n as Interactable
		if it == null or not it.in_range(self) or not it.can_interact(self):
			continue
		var d: float = it.global_position.distance_squared_to(global_position)
		if it is ReviveInteractable:
			d -= 1000000.0 # a downed teammate always wins over a lever or pedestal that is also in range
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
	if sender != peer_id or knocked_out or caged:
		return
	var it: Interactable = get_node_or_null(target) as Interactable
	if it == null:
		return
	_do_interact(it)


func _do_interact(it: Interactable) -> void:
	var ok: bool = it.try_interact(self)
	Log.event("interact", {"by": peer_id, "target": String(it.name), "ok": ok})
	if not ok:
		_refuse(it)


func _refuse(it: Interactable) -> void:
	var why: String = "Too far away" if not it.in_range(self, Interactable.RANGE_SLACK) else "Can't do that right now"
	if peer_id == 1:
		_interact_refused(why)
	else:
		_interact_refused.rpc_id(peer_id, why)


## Host refused an interact: tell the owner why (shown as a toast by the controls layer).
@rpc("any_peer", "call_remote", "reliable")
func _interact_refused(reason: String) -> void:
	if not is_multiplayer_authority() or (multiplayer.get_remote_sender_id() not in [0, 1]):
		return
	var layer: Node = get_tree().current_scene.get_node_or_null("Controls") if get_tree().current_scene != null else null
	if layer is ControlsLayer and (layer as ControlsLayer).prompts != null:
		(layer as ControlsLayer).prompts.toast(reason)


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


## Test helper (only on a logging host): put this hero in the holding cell as if a guard had caught them (`--cage-at=SECONDS`).
@rpc("any_peer", "call_local", "reliable")
func _test_cage() -> void:
	if not multiplayer.is_server() or not Log.enabled or not HoldingCells.has_cells(get_tree()):
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != peer_id:
		return
	send_to_cell(HoldingCells.slot_position(get_tree()))
	get_tree().call_group(HoldingCells.BARS_GROUP, &"close_bars")


# --- host-only state -------------------------------------------------------

func give_power(slot: int, id: StringName) -> void:
	if not multiplayer.is_server() or slot < 0 or slot >= SLOT_COUNT:
		push_warning("give_power is host-only and slot must be 0 or 1")
		return
	var s: Array[StringName] = power_slots.duplicate()
	s[slot] = id
	power_slots = s
	Game.stat_note_power(id)
	Log.event("power_given", {"id": peer_id, "slot": slot, "power": String(id)})


func clear_power(slot: int) -> void:
	give_power(slot, &"")


func set_carried(id: StringName) -> void:
	if not multiplayer.is_server():
		return
	carried_id = id


func knock_out(duration: float = KNOCKOUT_TIME) -> void:
	if not multiplayer.is_server() or knocked_out or caged or _grace_left > 0.0:
		return
	if BoothLoadout.consume_floor_charge(get_tree(), peer_id, "plot_armor"): # Phone Booth: a dramatic stumble, no jar
		_grace_left = REVIVE_GRACE
		Log.event("plot_armor_saved", {"id": peer_id})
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
	var rev_stats: RunStats = RunStats.of(get_tree())
	if rev_stats != null and by_peer != 0 and by_peer != peer_id:
		rev_stats.add(by_peer, &"revives_given") # revive hold and jar smash both end here


## Owner: tell every other peer this player just teleported (any distance) so their view snaps within one sync interval
## instead of lerping across the gap (feel/net_interpolator.gd). Call right after setting global_position.
func announce_teleport() -> void:
	if not is_multiplayer_authority():
		return
	reset_physics_interpolation()
	if multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty():
		_net_teleported.rpc(global_position)


@rpc("any_peer", "call_remote", "reliable")
func _net_teleported(pos: Vector3) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if sender != get_multiplayer_authority() or is_multiplayer_authority():
		return
	if net_interp != null:
		net_interp.snap_to(pos)


## Host: a guard caught this hero. Drops the prize, teleports the hero into the cell and freezes them there until a teammate opens the bars.
func send_to_cell(pos: Vector3) -> void:
	if not multiplayer.is_server() or caged or _grace_left > 0.0:
		return
	for n: Node in get_tree().get_nodes_in_group(VaultPrize.PRIZE_GROUP):
		(n as VaultPrize).release_hero(peer_id)
	if carried_id != &"":
		set_carried(&"")
	_host_hold = null
	Game.alarm_floor = maxi(Game.alarm_floor, DifficultyRules.alarm_floor_after_catch) # a catch means the guards know: the alarm never cools below this
	knocked_out = false
	caged = true
	powers.rpc_teleport.rpc_id(peer_id, pos)
	Log.event("sent_to_cell", {"id": peer_id})


## Host: the bars were opened (or the run reset): the hero walks free with a short grace period against being caught again.
func free_from_cell(by_peer: int = 0) -> void:
	if not multiplayer.is_server() or not caged:
		return
	caged = false
	_grace_left = REVIVE_GRACE
	Log.event("rescued", {"id": peer_id, "by": by_peer})
	Game.stat_add("rescued")


func set_carry_mode(mode: int) -> void:
	if multiplayer.is_server():
		carry_mode = mode


func _tick_host(delta: float) -> void:
	_grace_left = maxf(_grace_left - delta, 0.0)
	guard_blind_left = maxf(guard_blind_left - delta, 0.0)
	if _host_hold != null and not _host_hold_done:
		var it: Interactable = _host_hold
		if not is_instance_valid(it) or knocked_out or caged or not it.can_interact(self) or not it.in_range(self, Interactable.RANGE_SLACK):
			_host_hold = null
		else:
			_host_hold_t += delta
			if _host_hold_t >= _hold_need_for(it):
				_host_hold_done = true
				_do_interact(it)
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
	if knocked_out or caged:
		f |= GuardTarget.DOWNED
	if guard_blind_left > 0.0:
		f |= GuardTarget.HIDDEN
	return f


func _update_down_visual() -> void:
	if _body == null:
		return
	_body.rotation.x = deg_to_rad(90.0) if knocked_out else 0.0
	_body.rotation.y = visual_yaw
	_body.position = Vector3(0.0, (0.4 if knocked_out else 0.9) * body_scale, 0.0) + visual_offset


func _apply_body_scale() -> void:
	if _body == null or _shape_node == null:
		return
	var s: float = body_scale
	_body.scale = Vector3.ONE * s
	_apply_collider()
	_update_down_visual()
	if _label != null:
		_label.position.y = 2.2 * s
	if _camera != null:
		_camera.zoom = clampf(s, 0.6, 2.5)


## Capsule radius and height from body scale and crouch. Feet stay on the ground: the shape's centre is half its height up.
func _apply_collider() -> void:
	var cap: CapsuleShape3D = _shape_node.shape as CapsuleShape3D
	var s: float = body_scale
	cap.radius = 0.4 * s
	var full: float = minf(1.8 * s, MAX_COLLIDER_HEIGHT)
	cap.height = maxf(full * (tuning.crouch_height_mult if crouching else 1.0), cap.radius * 2.0 + 0.01)
	_shape_node.position.y = cap.height * 0.5


## Called by NetInterpolator every rendered frame: show the visual at an interpolated place (world-space offset).
func apply_visual_offset(offset_world: Vector3, yaw_off: float) -> void:
	visual_offset = global_transform.basis.inverse() * offset_world
	visual_yaw = yaw_off
	_update_down_visual()
	if _label != null:
		_label.position = Vector3(0.0, 2.2 * body_scale, 0.0) + visual_offset


func _make_name_label() -> void:
	var label: Label3D = Label3D.new()
	_label = label
	label.text = display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.2, 0)
	label.pixel_size = 0.006
	label.modulate = Mats.player_mat(color_index).albedo_color.lightened(0.25)
	label.no_depth_test = true
	label.visible = not is_multiplayer_authority() # your own plate is never shown (it filled the screen next to walls)
	add_child(label)


func _process(_delta: float) -> void:
	if _label == null or not _label.visible:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var dist: float = cam.global_position.distance_to(_label.global_position)
	_label.scale = Vector3.ONE * CameraClip.plate_scale(dist)
	_label.modulate.a = CameraClip.plate_alpha(dist)


func _log_position(delta: float) -> void:
	if not Log.enabled:
		return
	if is_multiplayer_authority():
		_true_log_accum += delta
		if _true_log_accum >= 0.1:
			_true_log_accum = 0.0
			Log.event("net_true", {"id": peer_id, "x": snappedf(global_position.x, 0.01), "y": snappedf(global_position.y, 0.01), "z": snappedf(global_position.z, 0.01), "t": snappedf(Time.get_unix_time_from_system(), 0.001)})
	_pos_log_accum += delta
	if _pos_log_accum >= POS_LOG_INTERVAL:
		_pos_log_accum = 0.0
		Log.event("pos", {"id": peer_id, "x": snappedf(global_position.x, 0.01), "y": snappedf(global_position.y, 0.01), "z": snappedf(global_position.z, 0.01)})
