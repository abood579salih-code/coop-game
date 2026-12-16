class_name VaultPrize
extends Interactable
## The thing worth stealing. Interact (host) hands it to a hero (carried_id = "vault_prize") and starts GETAWAY.
## If the carrier loses it (Phase drops whatever you carry) it reappears where they stood and can be picked up again.

const CARRY_ID: StringName = &"vault_prize"
const PRIZE_GROUP: StringName = &"vault_prize"
const LET_GO_SLACK: float = 0.75 ## a helper drifting this far past the grab gap lets go

var carrier: int = 0 ## peer id of the hero holding it, 0 = on the pedestal / dropped
var helper: int = 0 ## every peer (host RPC): the second hero holding on (heavy prize, DifficultyRules), 0 = none
var _home: Vector3 = Vector3.ZERO
var _gem: Node3D


func _ready() -> void:
	super()
	add_to_group(PRIZE_GROUP)
	prompt = "Grab the prize"
	interact_range = 3.0
	_home = position
	var base: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.2, 0.8, 1.2)
	base.mesh = bm
	base.position.y = 0.4
	base.material_override = Mats.get_mat("navy")
	add_child(base)
	var col: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	cs.position.y = 0.4
	col.add_child(cs)
	add_child(col)
	_gem = Node3D.new()
	_gem.position.y = 1.4
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.45
	sm.height = 0.9
	mi.mesh = sm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Mats.PALETTE["gold"]
	mat.emission_enabled = true
	mat.emission = Mats.PALETTE["gold"]
	mat.emission_energy_multiplier = 0.8
	mi.material_override = mat
	_gem.add_child(mi)
	var label: Label3D = Label3D.new()
	label.text = "THE PRIZE"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 0.9
	label.pixel_size = 0.008
	_gem.add_child(label)
	add_child(_gem)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return p != null and carrier == 0 and not p.knocked_out \
		and (Game.phase == Game.Phase.CAPER or Game.phase == Game.Phase.GETAWAY)


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	p.set_carried(CARRY_ID)
	_set_helper_to(0)
	_set_carrier.rpc(p.peer_id, position)
	Log.event("prize_grabbed", {"by": p.peer_id})
	if Game.phase == Game.Phase.CAPER:
		Game.set_phase(Game.Phase.GETAWAY)


func _physics_process(_delta: float) -> void:
	if carrier == 0 or not (not Net.is_online or multiplayer.is_server()):
		return
	var holder: Player = holder_node()
	if holder == null:
		_clear_modes()
		_set_carrier.rpc(0, _home)
	elif holder.carried_id != CARRY_ID:
		Log.event("prize_dropped", {"by": carrier})
		_clear_modes()
		_set_carrier.rpc(0, holder.global_position)
	else:
		_update_modes(holder)


## Host: a hero asks to hold on next to the carrier (or lets go again). Only one helper; the pair must stay close.
func toggle_helper(peer: int) -> void:
	if helper == peer:
		_set_helper_to(0)
		Log.event("carry_let_go", {"by": peer})
		return
	if helper != 0 or carrier == 0 or peer == carrier:
		return
	_set_helper_to(peer)
	Log.event("carry_grab_on", {"by": peer, "carrier": carrier})


## Host: this hero is leaving the prize (caught, left the game): the carrier drops it where they stand, a helper just lets go.
func release_hero(peer: int) -> void:
	if peer == helper:
		_set_helper_to(0)
		var hp: Player = _player_by_id(peer)
		if hp != null:
			hp.set_carry_mode(DifficultyRules.Carry.NONE)
	if peer == carrier and carrier != 0:
		var holder: Player = holder_node()
		Log.event("prize_dropped", {"by": carrier})
		_clear_modes()
		_set_carrier.rpc(0, holder.global_position if holder != null else _home)


func _update_modes(holder: Player) -> void:
	if not DifficultyRules.heavy_prize:
		return
	var hp: Player = _player_by_id(helper) if helper != 0 else null
	var gap: float = -1.0
	if helper != 0:
		if hp == null or hp.knocked_out or hp.caged or hp.carried_id != &"" \
				or _flat_gap(holder, hp) > DifficultyRules.duo_max_gap_m + LET_GO_SLACK:
			Log.event("carry_let_go", {"by": helper, "lost": true})
			if hp != null:
				hp.set_carry_mode(DifficultyRules.Carry.NONE)
			_set_helper_to(0)
			hp = null
		else:
			gap = _flat_gap(holder, hp)
	var mode: int = DifficultyRules.carry_mode_for(holder.body_scale > 1.5, gap)
	holder.set_carry_mode(mode)
	if hp != null:
		hp.set_carry_mode(DifficultyRules.Carry.DUO if mode == DifficultyRules.Carry.DUO else DifficultyRules.Carry.NONE)


func _clear_modes() -> void:
	_set_helper_to(0)
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.carry_mode != DifficultyRules.Carry.NONE:
			p.set_carry_mode(DifficultyRules.Carry.NONE)


func _set_helper_to(peer: int) -> void:
	if helper != peer:
		_set_helper.rpc(peer)


@rpc("authority", "call_local", "reliable")
func _set_helper(peer: int) -> void:
	helper = peer


func _player_by_id(peer: int) -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == peer:
			return p
	return null


static func _flat_gap(a: Node3D, b: Node3D) -> float:
	return Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()


## Host side: the player currently carrying the prize, or null.
func holder_node() -> Player:
	return _player_by_id(carrier)


@rpc("authority", "call_local", "reliable")
func _set_carrier(peer: int, pos: Vector3) -> void:
	if peer != 0 and carrier == 0:
		Sfx.play(&"prize_grab")
	carrier = peer
	position = pos
	_gem.visible = peer == 0
	Log.event("prize_state", {"carrier": peer})
