class_name GateSwitch
extends Interactable
## A lever or keypad that opens one gate of Level 01 (Level01.set_gate_open) for everyone. Host validates and broadcasts.
## Simplified vs the design: the keypad does not ask for the 3-digit code yet, and the card reader is not placed.

var gate_id: String = ""
var is_open: bool = false
var tall: bool = true ## lever (stands on the floor) or keypad (small panel at the marker height)

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	super()
	_mat = StandardMaterial3D.new()
	_mesh = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.4, 1.1, 0.4) if tall else Vector3(0.5, 0.6, 0.15)
	_mesh.mesh = bm
	_mesh.position.y = 0.55 if tall else 0.0
	_mesh.material_override = _mat
	add_child(_mesh)
	_refresh()


func can_interact(_player: Node3D) -> bool:
	return not is_open


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	Log.event("gate_switch", {"name": String(name), "gate": gate_id, "by": p.peer_id})
	_set_open.rpc(true)


@rpc("authority", "call_local", "reliable")
func _set_open(v: bool) -> void:
	is_open = v
	var level: Level01 = get_parent() as Level01
	if level != null:
		level.set_gate_open(gate_id, v)
	_refresh()


func _refresh() -> void:
	_mat.albedo_color = Mats.PALETTE["green"] if is_open else Mats.PALETTE["red"]
	prompt = "%s (done)" % gate_id if is_open else ("Pull the lever" if tall else "Use the keypad")
