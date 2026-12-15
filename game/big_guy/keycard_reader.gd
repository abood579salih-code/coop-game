class_name KeycardReader
extends Interactable
## Wall reader that opens a door. Only the Big Guy's Arms can swipe (the suit carries the henchman's keycard).
## `door` is a StaticBody3D placed by the level; it is hidden and loses its collision for everyone when opened.

var door: StaticBody3D
var opened: bool = false


func _ready() -> void:
	super()
	prompt = "Swipe keycard"
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.5, 0.8, 0.3)
	mi.mesh = bm
	mi.position.y = 1.4
	mi.material_override = Mats.get_mat("red")
	add_child(mi)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return not opened and p != null and p.suit != null and p.suit.has_role(p.peer_id, BigGuyRoles.ARMS)


func interact(player: Node3D) -> void:
	if opened:
		return
	Log.event("keycard_swipe", {"by": (player as Player).peer_id})
	_open.rpc()


@rpc("authority", "call_local", "reliable")
func _open() -> void:
	opened = true
	(get_child(0) as MeshInstance3D).material_override = Mats.get_mat("green")
	if door != null:
		door.visible = false
		for c: Node in door.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).set_deferred("disabled", true)
	Log.event("keycard_open")
