class_name Lever
extends Interactable
## Test interactable. Host toggles it, broadcasts the state, and hands the user a test power.

var is_on: bool = false
var _handle: MeshInstance3D


func _ready() -> void:
	super()
	prompt = "Pull lever"
	var base: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.5, 1.0, 0.5)
	base.mesh = bm
	base.position.y = 0.5
	base.material_override = Mats.get_mat("dark")
	add_child(base)
	var col: StaticBody3D = StaticBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = bm.size
	cs.shape = bs
	cs.position.y = 0.5
	col.add_child(cs)
	add_child(col)
	_handle = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(0.12, 0.7, 0.12)
	_handle.mesh = hm
	_handle.position = Vector3(0, 1.2, 0)
	add_child(_handle)
	_show_state()


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	_set_state.rpc(not is_on)
	Log.event("lever", {"on": is_on, "by": p.peer_id})
	var slot: int = 0 if p.power_slots[0] == &"" else 1
	p.give_power(slot, &"test_power")


@rpc("authority", "call_local", "reliable")
func _set_state(v: bool) -> void:
	is_on = v
	Sfx.play_at(&"lever", global_position)
	_show_state()
	Log.event("lever_state", {"on": v})


func _show_state() -> void:
	_handle.rotation.z = deg_to_rad(-35.0 if is_on else 35.0)
	_handle.material_override = Mats.get_mat("green" if is_on else "red")
