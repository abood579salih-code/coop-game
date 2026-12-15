class_name PowerPedestal
extends Interactable
## A canister on a pedestal. Interact (host side) puts its power in the player's first free slot. Infinite supply.

@export var power_id: StringName = &"shrink"
## false = only the glowing canister (levels that already model the plinth or display case).
@export var show_base: bool = true


func _ready() -> void:
	super()
	var def: PowerDef = PowerRegistry.get_def(power_id)
	prompt = "Take %s" % (def.display_name if def != null else String(power_id))
	if show_base:
		var base: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.9, 0.8, 0.9)
		base.mesh = bm
		base.position.y = 0.4
		base.material_override = Mats.get_mat("dark")
		add_child(base)
		var col: StaticBody3D = StaticBody3D.new()
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = bm.size
		cs.shape = bs
		cs.position.y = 0.4
		col.add_child(cs)
		add_child(col)
	var can: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = 0.25
	cm.height = 0.7
	can.mesh = cm
	can.position.y = 1.15
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = def.color if def != null else Color.WHITE
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 0.6
	can.material_override = mat
	add_child(can)
	var label: Label3D = Label3D.new()
	label.text = def.display_name if def != null else String(power_id)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.9
	label.pixel_size = 0.008
	add_child(label)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return p != null and not p.power_slots.has(power_id) and p.power_slots.has(&"")


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	var slot: int = p.power_slots.find(&"")
	if slot == -1:
		return
	p.give_power(slot, power_id)
	Log.event("pedestal", {"by": p.peer_id, "power": String(power_id), "slot": slot})
