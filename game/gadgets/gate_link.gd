class_name GateLink
extends RefCounted
## How gadgets talk to the level's gates without knowing the level class. The level (Level01, GadgetLab) is any
## ancestor with `set_gate_open(id: String, open: bool)` and `is_gate_open(id: String) -> bool`. Gates are local state on
## every peer; the gadget calls these from its own host-broadcast RPC so all peers agree.


static func level_of(from: Node) -> Node:
	var n: Node = from.get_parent()
	while n != null:
		if n.has_method("set_gate_open") and n.has_method("is_gate_open"):
			return n
		n = n.get_parent()
	return null


## Opens gate `gate_id` locally. Returns false when there is no level or the id is empty.
static func open(from: Node, gate_id: String) -> bool:
	if gate_id == "":
		return false
	var level: Node = level_of(from)
	if level == null:
		return false
	level.call("set_gate_open", gate_id, true)
	return true


static func is_open(from: Node, gate_id: String) -> bool:
	if gate_id == "":
		return false
	var level: Node = level_of(from)
	return level != null and bool(level.call("is_gate_open", gate_id))
