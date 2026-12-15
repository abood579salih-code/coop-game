class_name VaultPrize
extends Interactable
## The thing worth stealing. Interact (host) hands it to a hero (carried_id = "vault_prize") and starts GETAWAY.
## If the carrier loses it (Phase drops whatever you carry) it reappears where they stood and can be picked up again.

const CARRY_ID: StringName = &"vault_prize"

var carrier: int = 0 ## peer id of the hero holding it, 0 = on the pedestal / dropped
var _home: Vector3 = Vector3.ZERO
var _gem: Node3D


func _ready() -> void:
	super()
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
	_set_carrier.rpc(p.peer_id, position)
	Log.event("prize_grabbed", {"by": p.peer_id})
	if Game.phase == Game.Phase.CAPER:
		Game.set_phase(Game.Phase.GETAWAY)


func _physics_process(_delta: float) -> void:
	if carrier == 0 or not (not Net.is_online or multiplayer.is_server()):
		return
	var holder: Player = null
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == carrier:
			holder = p
	if holder == null:
		_set_carrier.rpc(0, _home)
	elif holder.carried_id != CARRY_ID:
		Log.event("prize_dropped", {"by": carrier})
		_set_carrier.rpc(0, holder.global_position)


## Host side: the player currently carrying the prize, or null.
func holder_node() -> Player:
	for n: Node in get_tree().get_nodes_in_group(&"players"):
		var p: Player = n as Player
		if p != null and p.peer_id == carrier:
			return p
	return null


@rpc("authority", "call_local", "reliable")
func _set_carrier(peer: int, pos: Vector3) -> void:
	if peer != 0 and carrier == 0:
		Sfx.play(&"prize_grab")
	carrier = peer
	position = pos
	_gem.visible = peer == 0
	Log.event("prize_state", {"carrier": peer})
