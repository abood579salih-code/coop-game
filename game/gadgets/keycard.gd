class_name Keycard
extends Gadget
## A staff keycard lying somewhere (the front desk). Interact to pocket it; it then floats over the holder's head on every
## screen so the team knows who has it. A knocked-out holder drops it where they fell; if the holder leaves the game it
## goes back home. Holding a card does not use the carry slot (you can hold the card AND the Centerpiece).
## Works from inside the Big Guy too: the suit's Arms interact on behalf of the occupant.
## Readers ask `Keycard.held_by(tree, peer, card_id)`.

const CARDS: StringName = &"keycard_item"
const HOST_TICK: float = 0.2

@export var card_id: String = "staff"
@export var color: Color = Color("3a86ff")

var holder: int = 0 ## peer id, 0 = lying in the world

var _home: Vector3
var _visual: Node3D
var _holder_node: Player
var _accum: float = 0.0
var _spin: float = 0.0


## The card with id `card_id` (or any card when "") held by `peer`, or null.
static func held_by(tree: SceneTree, peer: int, id: String) -> Keycard:
	if tree == null or peer <= 0:
		return null
	for n: Node in tree.get_nodes_in_group(CARDS):
		var c: Keycard = n as Keycard
		if c != null and c.holder == peer and (id == "" or c.card_id == id):
			return c
	return null


func _ready() -> void:
	super()
	add_to_group(CARDS)
	prompt = "Pocket the %s keycard" % card_id
	interact_range = 2.0
	_home = global_position if is_inside_tree() else position
	_visual = Node3D.new()
	_visual.name = "Card"
	add_child(_visual)
	GadgetFx.box(_visual, Vector3(0.36, 0.24, 0.025), Vector3.ZERO, GadgetFx.mat(color, 0.6))
	GadgetFx.box(_visual, Vector3(0.36, 0.05, 0.03), Vector3(0, 0.06, 0), GadgetFx.mat(Color("2b2d42")))
	GadgetFx.box(_visual, Vector3(0.08, 0.1, 0.03), Vector3(-0.1, -0.04, 0), GadgetFx.mat(Color("edf2f4")))
	var tag: Label3D = Label3D.new()
	tag.text = card_id.to_upper()
	tag.pixel_size = 0.0035
	tag.position = Vector3(0.05, -0.05, 0.02)
	_visual.add_child(tag)


func can_interact(player: Node3D) -> bool:
	var p: Player = player as Player
	return holder == 0 and p != null and not p.knocked_out


func interact(player: Node3D) -> void:
	var p: Player = player as Player
	Log.event("keycard_taken", {"card": card_id, "by": p.peer_id})
	_set_holder.rpc(p.peer_id, global_position)


@rpc("authority", "call_local", "reliable")
func _set_holder(peer: int, pos: Vector3) -> void:
	var had: int = holder
	holder = peer
	_holder_node = null
	if peer == 0:
		global_position = pos
		_visual.position = Vector3.ZERO
		GadgetFx.play_at(self, &"card_denied" if had != 0 else &"card_pickup", pos, -6.0, 0.8)
	else:
		GadgetFx.play_at(self, &"card_pickup", global_position)
		GadgetFx.burst(self, global_position, color, 12, 2.5, 0.05, 0.5, 120.0, -4.0, 1.0)
		GadgetFx.pop(_visual, 0.4, 0.3)
	Log.event("keycard_state", {"card": card_id, "holder": peer})


func _process(delta: float) -> void:
	if not GadgetFx.enabled():
		return
	_spin += delta
	if holder == 0:
		_visual.position = Vector3(0, 0.15 + sin(_spin * 2.5) * 0.06, 0)
		_visual.rotation.y = _spin * 1.6
		return
	if _holder_node == null or not is_instance_valid(_holder_node):
		_holder_node = find_player(holder)
	if _holder_node != null:
		_visual.global_position = _holder_node.global_position + Vector3(0, 2.35 + sin(_spin * 3.0) * 0.05, 0)
		_visual.rotation.y = _spin * 2.0


func _physics_process(delta: float) -> void:
	if holder == 0 or not is_host():
		return
	_accum += delta
	if _accum < HOST_TICK:
		return
	_accum = 0.0
	var p: Player = find_player(holder)
	if p == null:
		Log.event("keycard_returned", {"card": card_id})
		_set_holder.rpc(0, _home)
	elif p.knocked_out:
		Log.event("keycard_dropped", {"card": card_id, "by": holder})
		_set_holder.rpc(0, p.global_position + Vector3(0, 0.3, 0))


func _sync_to(peer: int) -> void:
	_set_holder.rpc_id(peer, holder, global_position)
