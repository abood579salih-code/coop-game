class_name Level03Switch
extends Interactable
## A lever or bolt that opens one Level03 gate for everyone (lever P1 = cargo lift, the dental side-door bolt, the
## holding cell bars). Host validates and broadcasts. `noise` is added to Gerald when pulled (P1: +4).

var gate_id: String = ""
var noise: float = 0.0
var label_text: String = "Pull the lever"
var once: bool = true
var is_open: bool = false

var _mat: StandardMaterial3D


func _ready() -> void:
	super()
	_mat = StandardMaterial3D.new()
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.4, 1.1, 0.4)
	mi.mesh = bm
	mi.position.y = 0.55
	mi.material_override = _mat
	add_child(mi)
	_refresh()


func can_interact(_player: Node3D) -> bool:
	return not (once and is_open)


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	var level: Level03 = get_parent() as Level03
	if level != null and noise > 0.0:
		level.gerald.add_noise(noise, global_position, gate_id)
	Log.event("gate_switch", {"name": String(name), "gate": gate_id, "by": p.peer_id})
	_set_open.rpc(not is_open)


@rpc("authority", "call_local", "reliable")
func _set_open(v: bool) -> void:
	is_open = v
	var level: Level03 = get_parent() as Level03
	if level != null:
		level.set_gate_open(gate_id, v)
	_refresh()


func _refresh() -> void:
	_mat.albedo_color = Mats.PALETTE["green"] if is_open else Mats.PALETTE["red"]
	prompt = label_text if not is_open else "%s (done)" % label_text
