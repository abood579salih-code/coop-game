class_name MaglockKey
extends Interactable
## Maglock key (Level 1 inside-man seal, docs/design/STEALTH_HEIST_V2.md "Spawns and inside man"). A small keycard on a plinth in the gallery wing.
## E takes it: the host hides it on every peer and emits `taken` (host only); InsideManSeal listens. Same name/path on every peer.

signal taken(peer_id: int)

const NODE_NAME: String = "MaglockKey"

var is_taken: bool = false


func _ready() -> void:
	super()
	prompt = "Take maglock key"
	interact_range = 2.4
	var plinth: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(0.6, 0.8, 0.6)
	plinth.mesh = pm
	plinth.position.y = 0.4
	add_child(plinth)
	var card: MeshInstance3D = MeshInstance3D.new()
	card.name = "Card"
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(0.34, 0.04, 0.22)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.8, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.7, 0.1)
	mat.emission_energy_multiplier = 1.2
	cm.material = mat
	card.mesh = cm
	card.position.y = 0.9
	add_child(card)


func can_interact(_player: Node3D) -> bool:
	return not is_taken


func interact(player: Node3D) -> void:
	if is_taken:
		return
	_rpc_taken.rpc()
	StealthEvents.say(get_tree(), "Maglock key taken.")
	taken.emit(int(player.get("peer_id")))


@rpc("authority", "call_local", "reliable")
func _rpc_taken() -> void:
	is_taken = true
	var c: Node3D = get_node_or_null("Card") as Node3D
	if c != null:
		c.visible = false
