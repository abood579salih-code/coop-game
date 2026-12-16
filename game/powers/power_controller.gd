class_name PowerController
extends Node
## Child of every Player (named "Powers"). Owns the player's behavior instances, cooldowns and fusion state.
## Owner: press(slot) -> behavior.activate() locally (movement effects) + request_activate RPC to the host.
## Host: validates, runs behavior.host_activate() (world effects) and sends effect RPCs to the affected owners.
## All RPCs are any_peer so they work whoever owns this node; each one validates its sender.

var player: Player
var behaviors: Dictionary = {} ## power id -> PowerBehavior
var last_slot: int = -1

var fusion_def: FusionDef
var fusion_behavior: FusionBehavior
var fusion_left: float = 0.0
var fusion_slot: int = -1

var _cd: Dictionary = {} ## owner-side cooldowns, power id -> seconds left
var _host_cd: Dictionary = {} ## host-side copy so a client cannot spam
var _fusion_cd: float = 0.0
var _filled: int = 0


func _ready() -> void:
	player = get_parent() as Player
	player.power_slots_changed.connect(_on_slots_changed)


func _physics_process(delta: float) -> void:
	for k: Variant in _cd.keys():
		_cd[k] = maxf(float(_cd[k]) - delta, 0.0)
	_fusion_cd = maxf(_fusion_cd - delta, 0.0)
	var owner_side: bool = player.is_multiplayer_authority()
	var host_side: bool = multiplayer.is_server()
	if host_side:
		for k: Variant in _host_cd.keys():
			_host_cd[k] = maxf(float(_host_cd[k]) - delta, 0.0)
		ShrinkBehavior.host_step_check(player)
	for b: PowerBehavior in behaviors.values():
		if owner_side:
			b.physics_tick(delta)
		if host_side:
			b.host_tick(delta)
	if fusion_def != null:
		if owner_side:
			fusion_behavior.physics_tick(delta)
		if host_side:
			fusion_behavior.host_tick(delta)
		fusion_left -= delta
		if fusion_left <= 0.0:
			_end_fusion()


func get_behavior(id: StringName) -> PowerBehavior:
	if behaviors.has(id):
		return behaviors[id]
	var def: PowerDef = PowerRegistry.get_def(id)
	if def == null or def.behavior == null:
		return null
	var b: PowerBehavior = (def.behavior as GDScript).new() as PowerBehavior
	b.name = String(id)
	b.player = player
	b.def = def
	b.finished.connect(func() -> void: _cd[id] = def.cooldown * BoothLoadout.cooldown_mult(get_tree(), player.peer_id, id))
	add_child(b)
	behaviors[id] = b
	return b


# --- owner side -----------------------------------------------------------------

func make_aim() -> Dictionary:
	var pitch: float = player.look_pitch
	var dir: Vector3 = Basis(Vector3.UP, player.look_yaw) * Vector3(0.0, sin(pitch), -cos(pitch))
	return {"origin": player.global_position + Vector3.UP * (1.4 * player.body_scale), "dir": dir, "pitch": pitch}


## Owner pressed power key `slot` (0 or 1).
func press(slot: int) -> void:
	last_slot = slot
	if fusion_behavior != null and fusion_slot == slot and fusion_behavior.is_actor():
		if _fusion_cd <= 0.0:
			_fusion_cd = fusion_def.cooldown
			fusion_behavior.activate()
			Log.event("fusion_used", {"id": player.peer_id, "fusion": String(fusion_def.id)})
			request_activate.rpc_id(1, slot, make_aim())
		return
	var id: StringName = player.power_slots[slot]
	if id == &"":
		Sfx.play(&"power_denied")
		return
	var b: PowerBehavior = get_behavior(id)
	if b == null:
		return
	if b.active:
		if b.toggleable:
			b.deactivate()
		return
	if float(_cd.get(id, 0.0)) > 0.0 or not b.can_activate():
		Log.event("power_blocked", {"id": player.peer_id, "power": String(id)})
		Sfx.play(&"power_denied")
		return
	b.activate()
	Log.event("power_activated", {"id": player.peer_id, "power": String(id), "slot": slot})
	request_activate.rpc_id(1, slot, make_aim())


func _on_slots_changed() -> void:
	if not player.is_multiplayer_authority():
		return
	var filled: int = player.power_slots.size() - player.power_slots.count(&"")
	if filled > _filled:
		Sfx.play(&"pickup")
	_filled = filled
	for id: StringName in behaviors:
		if not player.power_slots.has(id) and (behaviors[id] as PowerBehavior).active:
			(behaviors[id] as PowerBehavior).deactivate()


## "status" for the HUD: READY, ACTIVE 3.2s or cd 4.1s.
func slot_status(slot: int) -> String:
	if fusion_behavior != null and fusion_slot == slot and fusion_behavior.is_actor():
		return "%s %.0fs" % [fusion_def.display_name, fusion_left] + (" (cd)" if _fusion_cd > 0.0 else "")
	var id: StringName = player.power_slots[slot]
	if id == &"":
		return "empty"
	var def: PowerDef = PowerRegistry.get_def(id)
	var name: String = def.display_name if def != null else String(id)
	var b: PowerBehavior = behaviors.get(id)
	if b != null and b.active:
		return "%s ACTIVE %.1fs" % [name, maxf(b.time_left, 0.0)]
	var cd: float = float(_cd.get(id, 0.0))
	if cd > 0.0:
		return "%s cd %.1fs" % [name, cd]
	return "%s READY" % name


# --- host side ------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func request_activate(slot: int, aim: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	if sender != player.peer_id or player.knocked_out or slot < 0 or slot >= Player.SLOT_COUNT:
		return
	# Sanitize aim: the origin must be near the player, the direction a unit vector.
	var origin: Vector3 = aim.get("origin", player.global_position)
	if origin.distance_to(player.global_position) > 6.0:
		origin = player.global_position + Vector3.UP * 1.4
	var dir: Vector3 = (aim.get("dir", Vector3.FORWARD) as Vector3).normalized()
	var clean: Dictionary = {"origin": origin, "dir": dir, "pitch": float(aim.get("pitch", 0.0))}
	if fusion_behavior != null and fusion_slot == slot and fusion_behavior.is_actor():
		fusion_behavior.host_activate(clean)
		return
	var id: StringName = player.power_slots[slot]
	var b: PowerBehavior = get_behavior(id)
	if b == null:
		return
	if float(_host_cd.get(id, 0.0)) > 0.0:
		Log.event("power_rejected", {"id": player.peer_id, "power": String(id)})
		return
	var cdm: float = BoothLoadout.cooldown_mult(get_tree(), player.peer_id, id)
	_host_cd[id] = maxf((b.def as PowerDef).cooldown * cdm + (b.def as PowerDef).duration * BoothLoadout.duration_mult(get_tree(), player.peer_id, id) - 0.4, 0.0)
	var cursed_noise: float = BoothLoadout.cursed_noise(get_tree(), player.peer_id, id) # Phone Booth cursed power: every use is loud
	if cursed_noise > 0.0:
		Game.report_noise(player.global_position, cursed_noise)
	Log.event("power_host", {"id": player.peer_id, "power": String(id), "cd_mult": snappedf(cdm, 0.001), "noise": cursed_noise})
	b.host_activate(clean)
	rpc_fx.rpc(id, player.global_position, Vector3.ZERO)


# --- effect RPCs (host -> owner) --------------------------------------------------

func _from_host() -> bool:
	var sender: int = multiplayer.get_remote_sender_id()
	return sender == 0 or sender == 1


@rpc("any_peer", "call_local", "reliable")
func rpc_launch(vel: Vector3, time: float) -> void:
	if _from_host() and player.is_multiplayer_authority():
		player.launch(vel, time)
		Log.event("launched", {"id": player.peer_id, "speed": snappedf(vel.length(), 0.1), "time": snappedf(time, 0.01)})


@rpc("any_peer", "call_local", "reliable")
func rpc_root(seconds: float) -> void:
	if _from_host() and player.is_multiplayer_authority():
		player.rooted_left = seconds
		Log.event("rooted", {"id": player.peer_id, "seconds": seconds})


## Cosmetic only (vfx/power_fx.gd): the host tells everyone to play an effect and/or sound. No gameplay state.
@rpc("any_peer", "call_local", "reliable")
func rpc_fx(kind: StringName, a: Vector3, b: Vector3) -> void:
	if _from_host():
		if kind == &"fusion_fail_vfx":
			Moments.on_fusion_fail(a) ## the title card is not a VFX: it also runs headless
		PowerFx.play(player, kind, a, b)


## Host side: a power (or the fusion, `power_id` == &"") found no target. Give the cooldown back and tell the owner.
func host_miss(power_id: StringName, text: String = "No target") -> void:
	if not multiplayer.is_server():
		return
	if power_id != &"":
		_host_cd[power_id] = 0.0
	rpc_refund.rpc_id(player.peer_id, power_id, text)


@rpc("any_peer", "call_local", "reliable")
func rpc_refund(power_id: StringName, text: String) -> void:
	if not (_from_host() and player.is_multiplayer_authority()):
		return
	if power_id == &"":
		_fusion_cd = 0.0
	else:
		var b: PowerBehavior = behaviors.get(power_id)
		if b != null and b.active:
			b.deactivate()
		_cd[power_id] = 0.0
	rpc_toast(text)


## Host -> owner: a short message in the controls layer's toast line (also usable directly by the owner).
@rpc("any_peer", "call_local", "reliable")
func rpc_toast(text: String) -> void:
	if not (_from_host() and player.is_multiplayer_authority()):
		return
	var layer: Node = get_tree().current_scene.get_node_or_null("Controls") if get_tree().current_scene != null else null
	if layer is ControlsLayer and (layer as ControlsLayer).prompts != null:
		(layer as ControlsLayer).prompts.toast(text)


## Position only: velocity is deliberately kept (Swap quirk: swap mid-fall and you keep falling).
@rpc("any_peer", "call_local", "reliable")
func rpc_teleport(pos: Vector3) -> void:
	if _from_host() and player.is_multiplayer_authority():
		player.global_position = pos
		player.announce_teleport()
		Log.event("teleported", {"id": player.peer_id, "x": snappedf(pos.x, 0.01), "y": snappedf(pos.y, 0.01), "z": snappedf(pos.z, 0.01), "vy": snappedf(player.velocity.y, 0.01)})


# --- fusions ----------------------------------------------------------------------

@rpc("any_peer", "call_local", "reliable")
func fusion_begin(fusion_id: StringName, role: StringName, partner: int, duration: float) -> void:
	if not _from_host():
		return
	var def: FusionDef = FusionSystem.get_def(fusion_id)
	if def == null or def.behavior == null:
		return
	if fusion_behavior != null:
		_end_fusion()
	fusion_def = def
	fusion_left = duration
	fusion_behavior = (def.behavior as GDScript).new() as FusionBehavior
	fusion_behavior.name = "Fusion_" + String(def.id)
	fusion_behavior.player = player
	fusion_behavior.def = def
	fusion_behavior.role = role
	fusion_behavior.partner_id = partner
	add_child(fusion_behavior)
	fusion_slot = player.power_slots.find(role)
	_fusion_cd = 0.0
	if player.is_multiplayer_authority():
		fusion_behavior.on_start()
	Log.event("fusion_started", {"id": player.peer_id, "fusion": String(def.id), "role": String(role), "partner": partner})
	if role != &"rider":
		Moments.on_fusion(def.id, player.peer_id, partner)


func _end_fusion() -> void:
	if fusion_behavior == null:
		return
	if player.is_multiplayer_authority():
		fusion_behavior.on_end()
	Log.event("fusion_ended", {"id": player.peer_id, "fusion": String(fusion_def.id)})
	fusion_behavior.queue_free()
	fusion_behavior = null
	fusion_def = null
	fusion_slot = -1
	fusion_left = 0.0
